import Foundation

public struct DecisionLookup: Equatable {
    public let scope: JournalScope
    public let intentDigest: String
    public let revision: Int
}
public struct DecisionObservation: Equatable {
    public let receipt: DecisionReceipt
    public let revision: Int
    public let token: UUID
}

public struct DecisionJournalSnapshot: Equatable {
    public let intent: DecisionIntent
    public let revision: Int
    public let acknowledged: Bool
}

// Decision-local only. Shared load/match/weekly/decision admission remains the native owner's responsibility.
public final class DecisionJournal {
    private let scope: JournalScope
    private let file: AtomicJournalFile
    private var latest: DecisionObservation?
    private var observedRecord: Data?
    private struct Record: Codable {
        let schema: Int
        let scope: JournalScope
        let careerID: Int
        let sourceMatchOperationID: String
        let submission: Data
        let digest: String
        let revision: Int
        let acknowledged: Bool
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    public init(root: URL, scope: JournalScope) throws {
        self.scope = scope; file = try AtomicJournalFile(root: root, key: "decision-v1-" + scope.storageKey)
        try file.locked { _ = try read() }
    }
    private func read() throws -> (Record, DecisionIntent, Data)? {
        guard let data = try file.read() else { return nil }
        do {
            let outer = try MatchJSON.parse(data)
            try MatchJSON.keys(outer, ["payload", "checksum"], exact: true)
            let envelope = try JSONDecoder().decode(Envelope.self, from: data)
            guard journalSHA256(envelope.payload) == envelope.checksum else { throw JournalFailure.corrupt }
            let object = try MatchJSON.parse(envelope.payload)
            try MatchJSON.keys(object, ["schema", "scope", "careerID", "sourceMatchOperationID", "submission", "digest", "revision", "acknowledged"], exact: true)
            _ = try MatchJSON.integer(object["schema"], min: 1)
            _ = try MatchJSON.integer(object["careerID"], min: 1)
            _ = try MatchJSON.integer(object["revision"], min: 1, max: MatchJSON.max - 1)
            let r = try JSONDecoder().decode(Record.self, from: envelope.payload)
            guard r.schema == 1, r.scope == scope, r.revision >= 1,
                  let input = try JSONSerialization.jsonObject(with: r.submission) as? [String: Any] else { throw JournalFailure.corrupt }
            let intent = try DecisionIntent(scope: scope, careerID: r.careerID, sourceMatchOperationID: r.sourceMatchOperationID, input: input)
            guard intent.digest == r.digest, intent.submissionJSON == r.submission else { throw JournalFailure.corrupt }
            return (r, intent, data)
        } catch { throw JournalFailure.corrupt }
    }
    private func write(_ record: Record) throws {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(record)
        try file.replace(encoder.encode(Envelope(payload: payload, checksum: journalSHA256(payload))))
    }
    // Persist before any later dispatch. This API does not grant dispatch authority.
    public func begin(_ intent: DecisionIntent) throws {
        try file.locked {
            guard intent.scope == scope else { throw DecisionCoreFailure.invalidInput }
            let old = try read()
            guard old == nil || old!.0.acknowledged else { throw DecisionCoreFailure.pending }
            let revision = old.map { $0.0.revision + 1 } ?? 1
            guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
            latest = nil; observedRecord = nil
            try write(Record(schema: 1, scope: scope, careerID: intent.careerID, sourceMatchOperationID: intent.sourceMatchOperationID, submission: intent.submissionJSON, digest: intent.digest, revision: revision, acknowledged: false))
        }
    }
    public func snapshot() throws -> DecisionJournalSnapshot? {
        try file.locked {
            guard let r = try read() else { return nil }
            return DecisionJournalSnapshot(intent: r.1, revision: r.0.revision, acknowledged: r.0.acknowledged)
        }
    }
    public func pendingIntent() throws -> DecisionIntent? {
        try file.locked { guard let r = try read(), !r.0.acknowledged else { return nil }; return r.1 }
    }
    // Persist invalidation before network IO, so other scenes/processes cannot confirm an older result.
    public func beginObservation() throws -> DecisionLookup {
        latest = nil; observedRecord = nil
        return try file.locked {
            guard let r = try read(), !r.0.acknowledged else { throw DecisionCoreFailure.staleObservation }
            let revision = r.0.revision + 1
            guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
            try write(Record(schema: 1, scope: scope, careerID: r.0.careerID, sourceMatchOperationID: r.0.sourceMatchOperationID, submission: r.0.submission, digest: r.0.digest, revision: revision, acknowledged: false))
            return DecisionLookup(scope: scope, intentDigest: r.1.digest, revision: revision)
        }
    }
    @discardableResult public func observe(_ lookup: DecisionLookup, receiptData: Data?) throws -> DecisionObservation {
        return try file.locked {
            guard let r = try read(), !r.0.acknowledged, lookup.scope == scope, lookup.intentDigest == r.1.digest,
                  lookup.revision == r.0.revision else { throw DecisionCoreFailure.staleObservation }
            latest = nil; observedRecord = nil
            guard let receiptData else { throw DecisionCoreFailure.staleObservation }
            let receipt = try DecisionReceipt(data: receiptData, matching: r.1)
            let observation = DecisionObservation(receipt: receipt, revision: r.0.revision, token: UUID())
            latest = observation; observedRecord = r.2; return observation
        }
    }
    // Immediate local test/parse convenience; transport owners use beginObservation before the request.
    @discardableResult public func observe(_ receiptData: Data?) throws -> DecisionObservation {
        let lookup = try beginObservation()
        return try observe(lookup, receiptData: receiptData)
    }
    public func acknowledge(_ observation: DecisionObservation, authorize: (() throws -> Void)? = nil) throws {
        try file.locked {
            guard let r = try read(), !r.0.acknowledged, latest == observation, observedRecord == r.2,
                  observation.revision == r.0.revision, observation.receipt.completed else { throw DecisionCoreFailure.staleObservation }
            guard r.0.revision + 1 < MatchJSON.max else { throw JournalFailure.corrupt }
            try authorize?()
            try write(Record(schema: 1, scope: scope, careerID: r.0.careerID, sourceMatchOperationID: r.0.sourceMatchOperationID, submission: r.0.submission, digest: r.0.digest, revision: r.0.revision + 1, acknowledged: true))
            latest = nil; observedRecord = nil
        }
    }
}
