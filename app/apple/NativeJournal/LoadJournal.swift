import Foundation

public enum LoadPhase: String, Codable { case prepared, dispatched, unknown, rejected, confirmed, consumed }
public enum LoadRejection: String, Codable { case preDispatchValidation, explicitServerRejection }
public struct LoadJournalRecord: Codable, Equatable {
    public let schemaVersion: Int
    public let family: String
    public let intent: LoadIntent
    public var revision: Int
    public var observationGeneration: Int
    public var phase: LoadPhase
    public var rejection: LoadRejection?
    public var resolution: LoadReceipt?
    public var blocksNewIntent: Bool { phase != .consumed }
    // Prepared on disk never proves that the command did not leave the process.
    public var requiresReconciliation: Bool { ![.confirmed, .consumed].contains(phase) }
}
public struct ReceiptObservation: Equatable {
    let scope: JournalScope
    let intentDigest: String
    let journalRevision: Int
    let generation: Int
}
private struct JournalEnvelope: Codable { let schemaVersion: Int; let payload: Data; let checksum: String }

// Optional host admission; standalone load callers retain their existing single-family behavior.
public protocol LoadJournalAdmission {
    func locked<T>(_ action: () throws -> T) throws -> T
    func validateNewLoad() throws
}

public actor LoadJournal {
    public let scope: JournalScope
    private let file: AtomicJournalFile
    private let admission: (any LoadJournalAdmission)?
    private var poisoned = false
    private var preparedHereRevision: Int?
    private var candidate: (ReceiptObservation, LoadReceipt)?

    public init(directory: URL, scope: JournalScope, admission: (any LoadJournalAdmission)? = nil) throws {
        self.scope = scope; file = try AtomicJournalFile(root: directory, key: scope.storageKey); self.admission = admission
    }
    private func transaction<T>(_ action: () throws -> T) throws -> T {
        guard !poisoned else { throw JournalFailure.persistenceFailed }
        do {
            if let admission { return try admission.locked { try file.locked(action) } }
            return try file.locked(action)
        }
        catch let error as JournalFailure {
            if [.inaccessible, .corrupt, .persistenceFailed].contains(error) {
                poisoned = true; candidate = nil; preparedHereRevision = nil
            }
            throw error
        }
    }
    private func readRecord() throws -> LoadJournalRecord? {
        guard !poisoned else { throw JournalFailure.persistenceFailed }
        do { return try decodeRecord() }
        catch { poisoned = true; candidate = nil; preparedHereRevision = nil; throw error }
    }
    private func decodeRecord() throws -> LoadJournalRecord? {
        guard !poisoned else { throw JournalFailure.persistenceFailed }
        return try Self.decode(try file.read(), scope: scope)
    }
    // Synchronous disk oracle for cross-family admission. Never substitutes an actor cache.
    public nonisolated static func readSnapshot(directory: URL, scope: JournalScope) throws -> LoadJournalRecord? {
        let file = try AtomicJournalFile(root: directory, key: scope.storageKey)
        return try file.locked { try decode(file.read(), scope: scope) }
    }
    private nonisolated static func decode(_ data: Data?, scope: JournalScope) throws -> LoadJournalRecord? {
        guard let data else { return nil }
        guard let envelope = try? JSONDecoder().decode(JournalEnvelope.self, from: data), envelope.schemaVersion == 1,
              envelope.checksum == journalSHA256(envelope.payload),
              let record = try? JSONDecoder().decode(LoadJournalRecord.self, from: envelope.payload),
              record.schemaVersion == 1, record.family == "career-load", record.revision > 0,
              record.revision <= 9_007_199_254_740_991, record.observationGeneration >= 0,
              record.observationGeneration <= 9_007_199_254_740_991 else { throw JournalFailure.corrupt }
        try record.intent.validated(for: scope)
        if [.confirmed, .consumed].contains(record.phase) {
            guard let receipt = record.resolution, receipt.completed else { throw JournalFailure.corrupt }
            try receipt.validated(matching: record.intent)
        } else if record.resolution != nil { throw JournalFailure.corrupt }
        guard (record.phase == .rejected) == (record.rejection != nil) else { throw JournalFailure.corrupt }
        return record
    }
    private func writeRecord(_ record: LoadJournalRecord) throws {
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
            let payload = try encoder.encode(record)
            try file.replace(encoder.encode(JournalEnvelope(schemaVersion: 1, payload: payload, checksum: journalSHA256(payload))))
        } catch { poisoned = true; candidate = nil; throw JournalFailure.persistenceFailed }
    }
    public func snapshot() throws -> LoadJournalRecord? { try transaction { try readRecord() } }
    @discardableResult
    public func prepare(_ intent: LoadIntent) throws -> LoadJournalRecord {
        try transaction {
            try intent.validated(for: scope)
            try admission?.validateNewLoad()
            let old = try readRecord()
            guard old?.blocksNewIntent != true else { throw JournalFailure.pendingOutcome }
            let record = LoadJournalRecord(schemaVersion: 1, family: "career-load", intent: intent,
                                           revision: try next(old?.revision ?? 0), observationGeneration: 0,
                                           phase: .prepared, rejection: nil, resolution: nil)
            try writeRecord(record); candidate = nil; preparedHereRevision = record.revision; return record
        }
    }
    private func next(_ value: Int) throws -> Int {
        guard value >= 0 && value < 9_007_199_254_740_991 else { throw JournalFailure.corrupt }; return value + 1
    }
    private func pending(_ revision: Int) throws -> LoadJournalRecord {
        guard let record = try readRecord(), record.revision == revision, record.requiresReconciliation else { throw JournalFailure.mismatchedIntent }; return record
    }
    @discardableResult
    public func markDispatched(revision: Int) throws -> LoadJournalRecord {
        try update(revision: revision, phase: .dispatched)
    }
    @discardableResult
    public func markUnknown(revision: Int) throws -> LoadJournalRecord { try update(revision: revision, phase: .unknown) }
    @discardableResult
    public func recordRejection(revision: Int, reason: LoadRejection) throws -> LoadJournalRecord {
        try update(revision: revision, phase: .rejected, rejection: reason)
    }
    private func update(revision: Int, phase: LoadPhase, rejection: LoadRejection? = nil) throws -> LoadJournalRecord {
        try transaction {
            var record = try pending(revision)
            if phase == .dispatched { guard record.phase == .prepared, preparedHereRevision == revision else { throw JournalFailure.pendingOutcome } }
            record.phase = phase; record.rejection = rejection; record.revision = try next(record.revision)
            try writeRecord(record); candidate = nil; preparedHereRevision = nil; return record
        }
    }
    public func beginObservation(revision: Int) throws -> ReceiptObservation {
        candidate = nil
        return try transaction {
            var record = try pending(revision)
            record.observationGeneration = try next(record.observationGeneration)
            try writeRecord(record)
            return ReceiptObservation(scope: scope, intentDigest: record.intent.digest, journalRevision: record.revision, generation: record.observationGeneration)
        }
    }
    public func invalidateObservation(revision: Int) throws {
        // The future session adapter calls this on context changes; it never erases domain intent.
        _ = try beginObservation(revision: revision)
        candidate = nil
    }
    private func matching(_ token: ReceiptObservation) throws -> LoadJournalRecord {
        let record = try pending(token.journalRevision)
        guard token.scope == scope, token.intentDigest == record.intent.digest, token.generation == record.observationGeneration else { throw JournalFailure.staleReceipt }; return record
    }
    public func observe(_ token: ReceiptObservation, sourceScope: JournalScope, receiptData: Data?) throws {
        try transaction {
            let record = try matching(token)
            candidate = nil
            guard sourceScope == scope, sourceScope == token.scope else { throw JournalFailure.staleReceipt }
            guard let receiptData else { throw JournalFailure.receiptRequired }
            let receipt = try LoadReceipt(data: receiptData, matching: record.intent)
            guard receipt.completed else { throw JournalFailure.receiptRequired }
            candidate = (token, receipt)
        }
    }
    @discardableResult
    public func acknowledge(_ token: ReceiptObservation, currentScope: JournalScope, authorize: (() throws -> Void)? = nil) throws -> LoadJournalRecord {
        try transaction {
            var record = try matching(token)
            guard currentScope == scope else { candidate = nil; throw JournalFailure.staleReceipt }
            guard let (observed, receipt) = candidate, observed == token else { throw JournalFailure.receiptRequired }
            try authorize?()
            record.phase = .confirmed; record.rejection = nil; record.resolution = receipt; record.revision = try next(record.revision)
            try writeRecord(record); candidate = nil; return record
        }
    }
    @discardableResult
    public func consumeContinuation(revision: Int) throws -> LoadJournalRecord {
        try transaction {
            guard var record = try readRecord(), record.phase == .confirmed, record.revision == revision else { throw JournalFailure.mismatchedIntent }
            record.phase = .consumed; record.revision = try next(record.revision)
            try writeRecord(record); return record
        }
    }
}
