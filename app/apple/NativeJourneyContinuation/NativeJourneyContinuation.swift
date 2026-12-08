import Foundation

public enum NativeJourneyPhase: String, Codable { case staged, due, settled }
public struct NativeJourneyWeeklyWitness: Codable, Equatable {
    public let operationID: String
    public let intentDigest: String
    public let resultVersion: Int
    public let acknowledgementRevision: Int
}
public struct NativeJourneySource: Equatable {
    public let intent: MatchIntent
    public let receipt: MatchReceipt
    public let revision: Int
    public let phase: NativeJourneyPhase
    public let expectedAcknowledgementRevision: Int
    public let acknowledgementRevision: Int?
    public let weekly: NativeJourneyWeeklyWitness?
}

// Per-career source, independent of the replaceable account match journal. Call under shared admission.
final class NativeJourneyContinuation {
    private struct Record: Codable {
        let schema: Int
        let scope: JournalScope
        let careerID: Int
        let submission: Data
        let digest: String
        let receipt: Data
        let revision: Int
        let phase: NativeJourneyPhase
        let expectedAcknowledgementRevision: Int
        let acknowledgementRevision: Int?
        let weekly: NativeJourneyWeeklyWitness?
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    private let file: AtomicJournalFile
    private let scope: JournalScope
    private let careerID: Int
    private let retainedOperationID: String?
    init(directory: URL, scope: JournalScope, careerID: Int, retainedOperationID: String? = nil) throws {
        guard JournalScope.validID(careerID) else { throw JournalFailure.invalidIntent }
        if let retainedOperationID { guard WeeklyIntent.validUUID(retainedOperationID) else { throw JournalFailure.invalidIntent } }
        self.scope = scope; self.careerID = careerID
        self.retainedOperationID = retainedOperationID
        let key = retainedOperationID.map { "journey-cycle-v1-" + scope.storageKey + "-\(careerID)-" + journalSHA256(Data($0.utf8)) }
            ?? "journey-v1-" + scope.storageKey + "-career-\(careerID)"
        file = try AtomicJournalFile(root:directory,key:key,maximumBytes:256 * 1024)
    }
    private func read() throws -> NativeJourneySource? {
        guard let data = try file.read() else { return nil }
        do {
            let object = try MatchJSON.parse(data)
            try MatchJSON.keys(object,["payload","checksum"],exact:true)
            let envelope = try JSONDecoder().decode(Envelope.self,from:data)
            guard envelope.checksum == journalSHA256(envelope.payload) else { throw JournalFailure.corrupt }
            let payload = try MatchJSON.parse(envelope.payload)
            try MatchJSON.keys(payload,["schema","scope","careerID","submission","digest","receipt","revision","phase","expectedAcknowledgementRevision","acknowledgementRevision","weekly"])
            let record = try JSONDecoder().decode(Record.self,from:envelope.payload)
            guard [1,2].contains(try MatchJSON.integer(payload["schema"])),
                  try MatchJSON.integer(payload["careerID"],min:1) == careerID,
                  try MatchJSON.integer(payload["revision"],min:1,max:MatchJSON.max - 1) == record.revision,
                  try MatchJSON.integer(payload["expectedAcknowledgementRevision"],min:2,max:MatchJSON.max - 1) == record.expectedAcknowledgementRevision,
                  record.scope == scope, record.submission.count <= 16384 else { throw JournalFailure.corrupt }
            let intent = try MatchIntent(scope:scope,careerID:careerID,input:MatchJSON.parse(record.submission))
            guard MatchIntent.supportedFriendlyRound(intent.fixtureIndex) != nil,intent.digest == record.digest,intent.submissionJSON == record.submission,
                  retainedOperationID == nil || retainedOperationID == intent.operationID else { throw JournalFailure.corrupt }
            let receipt = try MatchReceipt(data:record.receipt,matching:intent)
            guard receipt.completed else { throw JournalFailure.corrupt }
            if [.due,.settled].contains(record.phase) {
                guard try MatchJSON.integer(payload["acknowledgementRevision"],min:2) == record.expectedAcknowledgementRevision,
                      record.acknowledgementRevision == record.expectedAcknowledgementRevision else { throw JournalFailure.corrupt }
            } else { guard record.acknowledgementRevision == nil else { throw JournalFailure.corrupt } }
            if record.phase == .settled {
                guard record.schema == 2,let weekly = record.weekly,let object = payload["weekly"] as? [String:Any] else { throw JournalFailure.corrupt }
                try MatchJSON.keys(object,["operationID","intentDigest","resultVersion","acknowledgementRevision"],exact:true)
                guard WeeklyIntent.validUUID(weekly.operationID),try MatchEffect.hash(weekly.intentDigest) == weekly.intentDigest,
                      try MatchJSON.integer(object["resultVersion"],min:intent.expectedVersion + 2) == weekly.resultVersion,
                      try MatchJSON.integer(object["acknowledgementRevision"],min:2) == weekly.acknowledgementRevision else { throw JournalFailure.corrupt }
            } else { guard record.weekly == nil else { throw JournalFailure.corrupt } }
            return NativeJourneySource(intent:intent,receipt:receipt,revision:record.revision,phase:record.phase,
                expectedAcknowledgementRevision:record.expectedAcknowledgementRevision,acknowledgementRevision:record.acknowledgementRevision,weekly:record.weekly)
        } catch { throw JournalFailure.corrupt }
    }
    private func write(intent: MatchIntent,receipt: MatchReceipt,revision: Int,phase: NativeJourneyPhase,expected: Int,witness: Int?,weekly:NativeJourneyWeeklyWitness? = nil) throws {
        guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let record = Record(schema:2,scope:scope,careerID:careerID,submission:intent.submissionJSON,digest:intent.digest,receipt:receipt.rawJSON,
            revision:revision,phase:phase,expectedAcknowledgementRevision:expected,acknowledgementRevision:witness,weekly:weekly)
        let payload = try encoder.encode(record)
        try file.replace(encoder.encode(Envelope(payload:payload,checksum:journalSHA256(payload))))
    }
    func snapshot() throws -> NativeJourneySource? { try file.locked { try read() } }
    // Snapshot/copy locks are sequential: callers may publish a pointer only after this returns.
    func copyValidatedLegacy(from legacy: NativeJourneyContinuation) throws -> NativeJourneySource? {
        guard retainedOperationID != nil,legacy.retainedOperationID == nil,legacy.scope == scope,legacy.careerID == careerID else { throw JournalFailure.mismatchedIntent }
        let copied: (Data,NativeJourneySource)? = try legacy.file.locked {
            guard let source = try legacy.read(),let bytes = try legacy.file.read() else { return nil };return (bytes,source)
        }
        guard let (bytes,source) = copied else { return nil }
        guard source.intent.operationID == retainedOperationID else { throw JournalFailure.mismatchedIntent }
        return try file.locked {
            if let old = try read() {
                guard old.intent == source.intent,old.receipt == source.receipt else { throw JournalFailure.corrupt }
                if old.phase == .settled {
                    guard source.phase != .settled || old.weekly == source.weekly else { throw JournalFailure.corrupt };return old
                }
                if old.phase == .due && source.phase == .staged { return old }
                if old.phase == source.phase,old.expectedAcknowledgementRevision == source.expectedAcknowledgementRevision,
                   old.acknowledgementRevision == source.acknowledgementRevision,old.weekly == source.weekly { return old }
                guard source.expectedAcknowledgementRevision >= old.expectedAcknowledgementRevision,
                      (source.phase == .staged && old.phase == .staged) || (source.phase != .staged && source.acknowledgementRevision != nil) else { throw JournalFailure.corrupt }
            }
            try file.replace(bytes)
            guard let result = try read() else { throw JournalFailure.persistenceFailed };return result
        }
    }
    // The actual MatchJournal has checked its latest receipt candidate before invoking this hook.
    func stage(intent: MatchIntent,observation: MatchObservation) throws {
        try file.locked {
            guard intent.scope == scope,intent.careerID == careerID,(retainedOperationID == nil || retainedOperationID == intent.operationID),observation.receipt.completed,
                  observation.revision >= 1,observation.revision < MatchJSON.max - 1 else { throw JournalFailure.mismatchedIntent }
            let receipt = try MatchReceipt(data:observation.receipt.rawJSON,matching:intent)
            let old = try read()
            if let old {
                guard old.intent == intent,old.receipt.effect == receipt.effect,old.receipt.completedAt == receipt.completedAt,
                      old.phase == .staged,observation.revision + 1 >= old.expectedAcknowledgementRevision else { throw JournalFailure.pendingOutcome }
            }
            try write(intent:intent,receipt:receipt,revision:(old?.revision ?? 0) + 1,phase:.staged,expected:observation.revision + 1,witness:nil)
        }
    }
    // Only an existing staged source AND the exact durable local match acknowledgement can publish due.
    func witness(_ acknowledged: MatchJournalSnapshot) throws -> NativeJourneySource {
        try file.locked {
            guard acknowledged.acknowledged,let old = try read(),old.intent == acknowledged.intent,
                  old.expectedAcknowledgementRevision == acknowledged.revision else { throw JournalFailure.mismatchedIntent }
            if [.due,.settled].contains(old.phase) { return old }
            try write(intent:old.intent,receipt:old.receipt,revision:old.revision + 1,phase:.due,expected:old.expectedAcknowledgementRevision,witness:acknowledged.revision)
            guard let published = try read() else { throw JournalFailure.persistenceFailed }; return published
        }
    }
    func settle(_ weekly:NativeWeeklySource) throws -> NativeJourneySource {
        try file.locked {
            guard weekly.phase == .acknowledged,let ack = weekly.acknowledgementRevision,
                  weekly.intent.scope == scope,weekly.intent.careerID == careerID,
                  let old = try read(),old.phase != .staged,weekly.intent.sourceMatchOperationID == old.intent.operationID,
                  weekly.intent.expectedVersion >= old.intent.expectedVersion + 1 else { throw JournalFailure.mismatchedIntent }
            let witness = NativeJourneyWeeklyWitness(operationID:weekly.intent.operationID,intentDigest:weekly.intent.digest,
                resultVersion:weekly.intent.expectedVersion + 1,acknowledgementRevision:ack)
            if old.phase == .settled { guard old.weekly == witness else { throw JournalFailure.mismatchedIntent };return old }
            try write(intent:old.intent,receipt:old.receipt,revision:old.revision + 1,phase:.settled,expected:old.expectedAcknowledgementRevision,
                witness:old.acknowledgementRevision,weekly:witness)
            guard let result = try read() else { throw JournalFailure.persistenceFailed };return result
        }
    }
}
