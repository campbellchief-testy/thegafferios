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
        let current = try match.snapshot()
        guard current?.acknowledged != false else { throw JournalFailure.pendingOutcome }
        if let current { _ = try witnessedSource(current) }
    }
    private func requireLoadCompleted() throws {
        guard try LoadJournal.readSnapshot(directory: directory, scope: scope)?.blocksNewIntent != true else { throw JournalFailure.pendingOutcome }
    }
    public func beginMatch(_ intent: MatchIntent) throws -> MatchJournalSnapshot {
        try locked {
            guard intent.scope == scope else { throw JournalFailure.mismatchedIntent }
            try requireLoadCompleted()
            if let old = try match.snapshot(),old.acknowledged { _ = try witnessedSource(old) }
            // Keep a career's due source until its explicit downstream settlement can retire it.
            guard try continuation(intent.careerID).snapshot() == nil else { throw JournalFailure.pendingOutcome }
            try match.begin(intent)
            guard let created = try match.snapshot(), created.intent == intent, !created.acknowledged else { throw JournalFailure.persistenceFailed }
            return created
        }
    }
    public func matchSnapshot() throws -> MatchJournalSnapshot? {
        try locked {
            let current = try match.snapshot()
            if let current,current.acknowledged { _ = try witnessedSource(current) }
            return current
        }
    }
    private func continuation(_ careerID: Int) throws -> NativeJourneyContinuation {
        try NativeJourneyContinuation(directory:directory,scope:scope,careerID:careerID)
    }
    private func witnessedSource(_ current: MatchJournalSnapshot) throws -> NativeJourneySource {
        try continuation(current.intent.careerID).witness(current)
    }
    public func journeySource(careerID: Int) throws -> NativeJourneySource? {
        try locked {
            let source = try continuation(careerID).snapshot()
            if source?.phase == .staged,let current = try match.snapshot(),current.acknowledged,
               current.intent.careerID == careerID { return try witnessedSource(current) }
            return source
        }
    }
    public func beginMatchObservation() throws -> MatchLookup {
        try locked { try requireLoadCompleted(); return try match.beginObservation() }
    }
    public func observeMatch(_ lookup: MatchLookup, data: Data?) throws -> MatchObservation {
        try locked { try requireLoadCompleted(); return try match.observe(lookup, receiptData: data) }
    }
    public func acknowledgeMatch(_ observation: MatchObservation, authorize: @escaping () throws -> Void) throws {
        try locked {
            try requireLoadCompleted()
            guard let pending = try match.snapshot(),!pending.acknowledged else { throw JournalFailure.mismatchedIntent }
            let source = try continuation(pending.intent.careerID)
            try match.acknowledge(observation) {
                try authorize()
                try source.stage(intent:pending.intent,observation:observation)
                // Persisting the source can take time; recheck the synchronous view fence before match ack.
                try authorize()
            }
            guard let acknowledged = try match.snapshot(),acknowledged.acknowledged,
                  acknowledged.intent == pending.intent,acknowledged.revision == observation.revision + 1 else { throw JournalFailure.mismatchedIntent }
            _ = try source.witness(acknowledged)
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
