import Foundation

public enum NativeJourneyPhase: String, Codable { case staged, due }
public struct NativeJourneySource: Equatable {
    public let intent: MatchIntent
    public let receipt: MatchReceipt
    public let revision: Int
    public let phase: NativeJourneyPhase
    public let expectedAcknowledgementRevision: Int
    public let acknowledgementRevision: Int?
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
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    private let file: AtomicJournalFile
    private let scope: JournalScope
    private let careerID: Int
    init(directory: URL, scope: JournalScope, careerID: Int) throws {
        guard JournalScope.validID(careerID) else { throw JournalFailure.invalidIntent }
        self.scope = scope; self.careerID = careerID
        file = try AtomicJournalFile(root:directory,key:"journey-v1-" + scope.storageKey + "-career-\(careerID)",maximumBytes:256 * 1024)
    }
    private func read() throws -> NativeJourneySource? {
        guard let data = try file.read() else { return nil }
        do {
            let object = try MatchJSON.parse(data)
            try MatchJSON.keys(object,["payload","checksum"],exact:true)
            let envelope = try JSONDecoder().decode(Envelope.self,from:data)
            guard envelope.checksum == journalSHA256(envelope.payload) else { throw JournalFailure.corrupt }
            let payload = try MatchJSON.parse(envelope.payload)
            try MatchJSON.keys(payload,["schema","scope","careerID","submission","digest","receipt","revision","phase","expectedAcknowledgementRevision","acknowledgementRevision"])
            let record = try JSONDecoder().decode(Record.self,from:envelope.payload)
            guard try MatchJSON.integer(payload["schema"]) == 1,
                  try MatchJSON.integer(payload["careerID"],min:1) == careerID,
                  try MatchJSON.integer(payload["revision"],min:1,max:MatchJSON.max - 1) == record.revision,
                  try MatchJSON.integer(payload["expectedAcknowledgementRevision"],min:2,max:MatchJSON.max - 1) == record.expectedAcknowledgementRevision,
                  record.scope == scope, record.submission.count <= 16384 else { throw JournalFailure.corrupt }
            let intent = try MatchIntent(scope:scope,careerID:careerID,input:MatchJSON.parse(record.submission))
            guard intent.fixtureIndex == -4,intent.digest == record.digest,intent.submissionJSON == record.submission else { throw JournalFailure.corrupt }
            let receipt = try MatchReceipt(data:record.receipt,matching:intent)
            guard receipt.completed else { throw JournalFailure.corrupt }
            if record.phase == .due {
                guard try MatchJSON.integer(payload["acknowledgementRevision"],min:2) == record.expectedAcknowledgementRevision,
                      record.acknowledgementRevision == record.expectedAcknowledgementRevision else { throw JournalFailure.corrupt }
            } else { guard record.acknowledgementRevision == nil else { throw JournalFailure.corrupt } }
            return NativeJourneySource(intent:intent,receipt:receipt,revision:record.revision,phase:record.phase,
                expectedAcknowledgementRevision:record.expectedAcknowledgementRevision,acknowledgementRevision:record.acknowledgementRevision)
        } catch { throw JournalFailure.corrupt }
    }
    private func write(intent: MatchIntent,receipt: MatchReceipt,revision: Int,phase: NativeJourneyPhase,expected: Int,witness: Int?) throws {
        guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let record = Record(schema:1,scope:scope,careerID:careerID,submission:intent.submissionJSON,digest:intent.digest,receipt:receipt.rawJSON,
            revision:revision,phase:phase,expectedAcknowledgementRevision:expected,acknowledgementRevision:witness)
        let payload = try encoder.encode(record)
        try file.replace(encoder.encode(Envelope(payload:payload,checksum:journalSHA256(payload))))
    }
    func snapshot() throws -> NativeJourneySource? { try file.locked { try read() } }
    // The actual MatchJournal has checked its latest receipt candidate before invoking this hook.
    func stage(intent: MatchIntent,observation: MatchObservation) throws {
        try file.locked {
            guard intent.scope == scope,intent.careerID == careerID,observation.receipt.completed,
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
            if old.phase == .due { return old }
            try write(intent:old.intent,receipt:old.receipt,revision:old.revision + 1,phase:.due,expected:old.expectedAcknowledgementRevision,witness:acknowledged.revision)
            guard let published = try read() else { throw JournalFailure.persistenceFailed }; return published
        }
    }
}
