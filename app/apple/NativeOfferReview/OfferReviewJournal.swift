import Foundation

public struct OfferReviewLookup: Equatable {
    public let scope: JournalScope
    public let intentDigest: String
    public let revision: Int
}
public struct OfferReviewObservation: Equatable {
    public let receipt: OfferReviewReceipt
    public let revision: Int
    public let token: UUID
}

public struct OfferReviewJournalSnapshot: Equatable {
    public let intent: OfferReviewIntent
    public let revision: Int
    public let acknowledged: Bool
}

// Local durable outcome only; the host must hold shared all-family admission before dispatch.
public final class OfferReviewJournal {
    private let scope: JournalScope
    private let file: AtomicJournalFile
    private var latest: OfferReviewObservation?
    private var observedRecord: Data?
    private struct Record: Codable {
        let schema: Int
        let scope: JournalScope
        let careerID: Int
        let sourceMatchOperationID: String
        let submission: Data
        let witness: Data
        let digest: String
        let revision: Int
        let acknowledged: Bool
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    public init(root: URL, scope: JournalScope) throws {
        self.scope = scope; file = try AtomicJournalFile(root: root, key: "offer-review-v1-" + scope.storageKey, maximumBytes: 2*1024*1024)
        try file.locked { _ = try read() }
    }
    private func read() throws -> (Record, OfferReviewIntent, Data)? {
        guard let data = try file.read() else { return nil }
        do {
            let outer = try MatchJSON.parse(data)
            try MatchJSON.keys(outer, ["payload", "checksum"], exact: true)
            let envelope = try JSONDecoder().decode(Envelope.self, from: data)
            guard journalSHA256(envelope.payload) == envelope.checksum else { throw JournalFailure.corrupt }
            let object = try MatchJSON.parse(envelope.payload)
            try MatchJSON.keys(object, ["schema", "scope", "careerID", "sourceMatchOperationID", "submission", "witness", "digest", "revision", "acknowledged"], exact: true)
            _ = try MatchJSON.integer(object["schema"], min: 1)
            _ = try MatchJSON.integer(object["careerID"], min: 1)
            _ = try MatchJSON.integer(object["revision"], min: 1, max: MatchJSON.max - 1)
            guard let rawScope=object["scope"] as? [String:Any] else { throw JournalFailure.corrupt }
            try MatchJSON.keys(rawScope,["applicationBase","accountID"],exact:true)
            guard rawScope["applicationBase"] as? String==scope.applicationBase,
                  try MatchJSON.integer(rawScope["accountID"],min:1)==scope.accountID else { throw JournalFailure.corrupt }
            let r = try JSONDecoder().decode(Record.self, from: envelope.payload)
            guard r.schema == 1, r.scope == scope, r.revision >= 1,
                  r.sourceMatchOperationID == (try MatchJSON.parse(r.submission))["source_match_operation_id"] as? String else { throw JournalFailure.corrupt }
            let intent = try OfferReviewIntent(scope: scope, careerID: r.careerID, inputJSON: r.submission, witnessJSON: r.witness)
            guard intent.digest == r.digest, intent.submissionJSON == r.submission, intent.witnessJSON == r.witness else { throw JournalFailure.corrupt }
            return (r, intent, data)
        } catch { throw JournalFailure.corrupt }
    }
    private func write(_ record: Record) throws {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(record)
        try file.replace(encoder.encode(Envelope(payload: payload, checksum: journalSHA256(payload))))
    }
    // Persist before any later dispatch. This API does not grant dispatch authority.
    public func begin(_ intent: OfferReviewIntent) throws {
        try file.locked {
            guard intent.scope == scope else { throw OfferReviewCoreFailure.invalidInput }
            let old = try read()
            guard old == nil || old!.0.acknowledged else { throw OfferReviewCoreFailure.pending }
            let revision = old.map { $0.0.revision + 1 } ?? 1
            guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
            latest = nil; observedRecord = nil
            try write(Record(schema: 1, scope: scope, careerID: intent.careerID, sourceMatchOperationID: intent.sourceMatchOperationID, submission: intent.submissionJSON, witness: intent.witnessJSON, digest: intent.digest, revision: revision, acknowledged: false))
        }
    }
    public func snapshot() throws -> OfferReviewJournalSnapshot? {
        try file.locked {
            guard let r = try read() else { return nil }
            return OfferReviewJournalSnapshot(intent: r.1, revision: r.0.revision, acknowledged: r.0.acknowledged)
        }
    }
    public func pendingIntent() throws -> OfferReviewIntent? {
        try file.locked { guard let r = try read(), !r.0.acknowledged else { return nil }; return r.1 }
    }
    // Persist invalidation before network IO, so other scenes/processes cannot confirm an older result.
    public func beginObservation() throws -> OfferReviewLookup {
        latest = nil; observedRecord = nil
        return try file.locked {
            guard let r = try read(), !r.0.acknowledged else { throw OfferReviewCoreFailure.staleObservation }
            let revision = r.0.revision + 1
            guard revision < MatchJSON.max else { throw JournalFailure.corrupt }
            try write(Record(schema: 1, scope: scope, careerID: r.0.careerID, sourceMatchOperationID: r.0.sourceMatchOperationID, submission: r.0.submission, witness: r.0.witness, digest: r.0.digest, revision: revision, acknowledged: false))
            return OfferReviewLookup(scope: scope, intentDigest: r.1.digest, revision: revision)
        }
    }
    @discardableResult public func observe(_ lookup: OfferReviewLookup, receiptData: Data?) throws -> OfferReviewObservation {
        return try file.locked {
            guard let r = try read(), !r.0.acknowledged, lookup.scope == scope, lookup.intentDigest == r.1.digest,
                  lookup.revision == r.0.revision else { throw OfferReviewCoreFailure.staleObservation }
            latest = nil; observedRecord = nil
            guard let receiptData else { throw OfferReviewCoreFailure.staleObservation }
            let receipt = try OfferReviewReceipt(data: receiptData, matching: r.1)
            let observation = OfferReviewObservation(receipt: receipt, revision: r.0.revision, token: UUID())
            latest = observation; observedRecord = r.2; return observation
        }
    }
    // Immediate local test/parse convenience; transport owners use beginObservation before the request.
    @discardableResult public func observe(_ receiptData: Data?) throws -> OfferReviewObservation {
        let lookup = try beginObservation()
        return try observe(lookup, receiptData: receiptData)
    }
    public func acknowledge(_ observation: OfferReviewObservation, authorize: (() throws -> Void)? = nil) throws {
        try file.locked {
            guard let r = try read(), !r.0.acknowledged, latest == observation, observedRecord == r.2,
                  observation.revision == r.0.revision, observation.receipt.completed else { throw OfferReviewCoreFailure.staleObservation }
            guard r.0.revision + 1 < MatchJSON.max else { throw JournalFailure.corrupt }
            try authorize?()
            try write(Record(schema: 1, scope: scope, careerID: r.0.careerID, sourceMatchOperationID: r.0.sourceMatchOperationID, submission: r.0.submission, witness: r.0.witness, digest: r.0.digest, revision: r.0.revision + 1, acknowledged: true))
            latest = nil; observedRecord = nil
        }
    }
}
