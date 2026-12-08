import Foundation

// Exactly two command families. Every participating writer acquires this lock before a journal lock.
// No async operation or network request is permitted inside these synchronous closures.
public final class NativeCommandAdmission: LoadJournalAdmission {
    private let file: AtomicJournalFile
    private let directory: URL
    public let scope: JournalScope
    private let match: MatchJournal

    public init(directory: URL, scope: JournalScope) throws {
        self.directory = directory; self.scope = scope
        let shared = try AtomicJournalFile(root: directory, key: "command-admission-v1-" + scope.storageKey)
        file = shared
        match = try shared.locked { try MatchJournal(root: directory, scope: scope) }
    }
    public func locked<T>(_ action: () throws -> T) throws -> T { try file.locked(action) }

    // Called by LoadJournal.prepare while shared admission and its own load-file lock are held.
    public func validateNewLoad() throws {
        guard try match.snapshot()?.acknowledged != false else { throw JournalFailure.pendingOutcome }
    }
    private func requireLoadCompleted() throws {
        guard try LoadJournal.readSnapshot(directory: directory, scope: scope)?.blocksNewIntent != true else { throw JournalFailure.pendingOutcome }
    }
    public func beginMatch(_ intent: MatchIntent) throws -> MatchJournalSnapshot {
        try locked {
            guard intent.scope == scope else { throw JournalFailure.mismatchedIntent }
            try requireLoadCompleted()
            try match.begin(intent)
            guard let created = try match.snapshot(), created.intent == intent, !created.acknowledged else { throw JournalFailure.persistenceFailed }
            return created
        }
    }
    public func matchSnapshot() throws -> MatchJournalSnapshot? { try locked { try match.snapshot() } }
    public func beginMatchObservation() throws -> MatchLookup {
        try locked { try requireLoadCompleted(); return try match.beginObservation() }
    }
    public func observeMatch(_ lookup: MatchLookup, data: Data?) throws -> MatchObservation {
        try locked { try requireLoadCompleted(); return try match.observe(lookup, receiptData: data) }
    }
    public func acknowledgeMatch(_ observation: MatchObservation, authorize: @escaping () throws -> Void) throws {
        try locked {
            try requireLoadCompleted()
            try match.acknowledge(observation, authorize: authorize)
        }
    }
    // Last durable check + one-use permit consumption happen in this same critical section.
    public func authorizeLoadDispatch(intent: LoadIntent, revision: Int, consume: () throws -> Void) throws {
        try locked {
            try validateNewLoad()
            guard let current = try LoadJournal.readSnapshot(directory: directory, scope: scope),
                  current.intent == intent, current.revision == revision, current.phase == .dispatched else { throw JournalFailure.mismatchedIntent }
            try consume()
        }
    }
    public func authorizeMatchDispatch(intent: MatchIntent, revision: Int, consume: () throws -> Void) throws {
        try locked {
            try requireLoadCompleted()
            guard let current = try match.snapshot(), current.intent == intent, current.revision == revision,
                  !current.acknowledged else { throw JournalFailure.mismatchedIntent }
            try consume()
        }
    }
}
