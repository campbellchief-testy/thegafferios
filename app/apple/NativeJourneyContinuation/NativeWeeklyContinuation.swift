import Foundation

public enum NativeWeeklySourcePhase: String, Codable { case staged, acknowledged }
public struct NativeWeeklySource: Equatable {
    public let intent: WeeklyIntent
    public let receipt: WeeklyReceipt
    public let revision: Int
    public let phase: NativeWeeklySourcePhase
    public let expectedAcknowledgementRevision: Int
    public let acknowledgementRevision: Int?
}

// Retain the exact per-career outcome before the account weekly journal can be replaced.
final class NativeWeeklyContinuation {
    private struct Record: Codable {
        let schema: Int
        let scope: JournalScope
        let careerID: Int
        let sourceMatchOperationID: String
        let submission: Data
        let digest: String
        let receipt: Data
        let revision: Int
        let phase: NativeWeeklySourcePhase
        let expectedAcknowledgementRevision: Int
        let acknowledgementRevision: Int?
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    private let file: AtomicJournalFile
    private let scope: JournalScope
    private let careerID: Int
    private let retainedSourceMatchOperationID: String?
    init(directory: URL,scope: JournalScope,careerID: Int,retainedSourceMatchOperationID: String? = nil) throws {
        guard JournalScope.validID(careerID) else { throw JournalFailure.invalidIntent }
        if let retainedSourceMatchOperationID { guard WeeklyIntent.validUUID(retainedSourceMatchOperationID) else { throw JournalFailure.invalidIntent } }
        self.scope = scope; self.careerID = careerID
        self.retainedSourceMatchOperationID = retainedSourceMatchOperationID
        // 16MiB receipt + submission/metadata, base64 twice, fits below32MiB. No generic file limit changes.
        let key = retainedSourceMatchOperationID.map { "weekly-cycle-v1-" + scope.storageKey + "-\(careerID)-" + journalSHA256(Data($0.utf8)) }
            ?? "weekly-result-v1-" + scope.storageKey + "-career-\(careerID)"
        file = try AtomicJournalFile(root:directory,key:key,maximumBytes:32 * 1024 * 1024)
    }
    private func read() throws -> NativeWeeklySource? {
        guard let data = try file.read() else { return nil }
        do {
            try MatchJSON.keys(MatchJSON.parse(data),["payload","checksum"],exact:true)
            let envelope = try JSONDecoder().decode(Envelope.self,from:data)
            guard envelope.checksum == journalSHA256(envelope.payload) else { throw JournalFailure.corrupt }
            let object = try MatchJSON.parse(envelope.payload)
            try MatchJSON.keys(object,["schema","scope","careerID","sourceMatchOperationID","submission","digest","receipt","revision","phase","expectedAcknowledgementRevision","acknowledgementRevision"])
            let record = try JSONDecoder().decode(Record.self,from:envelope.payload)
            guard try MatchJSON.integer(object["schema"]) == 1,record.scope == scope,
                  try MatchJSON.integer(object["careerID"],min:1) == careerID,
                  try MatchJSON.integer(object["revision"],min:1,max:MatchJSON.max - 1) == record.revision,
                  try MatchJSON.integer(object["expectedAcknowledgementRevision"],min:2,max:MatchJSON.max - 1) == record.expectedAcknowledgementRevision else { throw JournalFailure.corrupt }
            let intent = try WeeklyIntent(scope:scope,careerID:careerID,sourceMatchOperationID:record.sourceMatchOperationID,inputJSON:record.submission)
            guard intent.digest == record.digest,intent.submissionJSON == record.submission,
                  retainedSourceMatchOperationID == nil || retainedSourceMatchOperationID == intent.sourceMatchOperationID else { throw JournalFailure.corrupt }
            let receipt = try WeeklyReceipt(data:record.receipt,matching:intent)
            guard receipt.completed else { throw JournalFailure.corrupt }
            if record.phase == .acknowledged {
                guard try MatchJSON.integer(object["acknowledgementRevision"],min:2) == record.expectedAcknowledgementRevision,
                      record.acknowledgementRevision == record.expectedAcknowledgementRevision else { throw JournalFailure.corrupt }
            } else { guard record.acknowledgementRevision == nil else { throw JournalFailure.corrupt } }
            return NativeWeeklySource(intent:intent,receipt:receipt,revision:record.revision,phase:record.phase,
                expectedAcknowledgementRevision:record.expectedAcknowledgementRevision,acknowledgementRevision:record.acknowledgementRevision)
        } catch { throw JournalFailure.corrupt }
    }
    private func write(intent:WeeklyIntent,receipt:WeeklyReceipt,revision:Int,phase:NativeWeeklySourcePhase,expected:Int,witness:Int?) throws {
        guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
        let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
        let record = Record(schema:1,scope:scope,careerID:careerID,sourceMatchOperationID:intent.sourceMatchOperationID,submission:intent.submissionJSON,
            digest:intent.digest,receipt:receipt.rawJSON,revision:revision,phase:phase,expectedAcknowledgementRevision:expected,acknowledgementRevision:witness)
        let payload = try encoder.encode(record)
        try file.replace(encoder.encode(Envelope(payload:payload,checksum:journalSHA256(payload))))
    }
    func snapshot() throws -> NativeWeeklySource? { try file.locked { try read() } }
    func copyValidatedLegacy(from legacy:NativeWeeklyContinuation) throws -> NativeWeeklySource? {
        guard retainedSourceMatchOperationID != nil,legacy.retainedSourceMatchOperationID == nil,legacy.scope == scope,legacy.careerID == careerID else { throw JournalFailure.mismatchedIntent }
        let copied:(Data,NativeWeeklySource)? = try legacy.file.locked {
            guard let source = try legacy.read(),let bytes = try legacy.file.read() else { return nil };return (bytes,source)
        }
        guard let(bytes,source) = copied else { return nil }
        guard source.intent.sourceMatchOperationID == retainedSourceMatchOperationID else { throw JournalFailure.mismatchedIntent }
        return try file.locked {
            if let old = try read() {
                guard old.intent == source.intent,old.receipt == source.receipt else { throw JournalFailure.corrupt }
                if old.phase == .acknowledged {
                    guard source.phase != .acknowledged || old.acknowledgementRevision == source.acknowledgementRevision else { throw JournalFailure.corrupt };return old
                }
                if old == source { return old }
                guard source.expectedAcknowledgementRevision >= old.expectedAcknowledgementRevision else { throw JournalFailure.corrupt }
            }
            try file.replace(bytes)
            guard let result = try read() else { throw JournalFailure.persistenceFailed };return result
        }
    }
    func stage(intent:WeeklyIntent,observation:WeeklyObservation) throws {
        try file.locked {
            guard intent.scope == scope,intent.careerID == careerID,(retainedSourceMatchOperationID == nil || retainedSourceMatchOperationID == intent.sourceMatchOperationID),observation.receipt.completed,
                  observation.revision >= 1,observation.revision < MatchJSON.max - 1 else { throw JournalFailure.mismatchedIntent }
            let receipt = try WeeklyReceipt(data:observation.receipt.rawJSON,matching:intent)
            let old = try read()
            if let old {
                guard old.intent == intent,old.receipt.effect == receipt.effect,old.receipt.completedAt == receipt.completedAt,
                      old.phase == .staged,observation.revision + 1 >= old.expectedAcknowledgementRevision else { throw JournalFailure.pendingOutcome }
            }
            try write(intent:intent,receipt:receipt,revision:(old?.revision ?? 0) + 1,phase:.staged,expected:observation.revision + 1,witness:nil)
        }
    }
    func witness(_ acknowledged:WeeklyJournalSnapshot) throws -> NativeWeeklySource {
        try file.locked {
            guard acknowledged.acknowledged,let old = try read(),old.intent == acknowledged.intent,
                  old.expectedAcknowledgementRevision == acknowledged.revision else { throw JournalFailure.mismatchedIntent }
            if old.phase == .acknowledged { return old }
            try write(intent:old.intent,receipt:old.receipt,revision:old.revision + 1,phase:.acknowledged,expected:old.expectedAcknowledgementRevision,witness:acknowledged.revision)
            guard let result = try read() else { throw JournalFailure.persistenceFailed };return result
        }
    }
}
