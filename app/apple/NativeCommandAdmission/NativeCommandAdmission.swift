import Foundation

// Load, first friendly and its weekly settlement. Every writer takes this lock before a journal lock.
// No async operation or network request is permitted inside these synchronous closures.
public final class NativeCommandAdmission: LoadJournalAdmission {
    private let file: AtomicJournalFile
    private let directory: URL
    public let scope: JournalScope
    private let match: MatchJournal
    private let weekly: WeeklyJournal

    public init(directory: URL, scope: JournalScope) throws {
        self.directory = directory; self.scope = scope
        let shared = try AtomicJournalFile(root: directory, key: "command-admission-v1-" + scope.storageKey)
        file = shared
        match = try shared.locked { try MatchJournal(root: directory, scope: scope) }
        weekly = try shared.locked { try WeeklyJournal(root:directory,scope:scope) }
    }
    public func locked<T>(_ action: () throws -> T) throws -> T { try file.locked(action) }

    // Called by LoadJournal.prepare while shared admission and its own load-file lock are held.
    public func validateNewLoad() throws {
        try requireWeeklyCompleted()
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
            try requireWeeklyCompleted()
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
            if let weekly = try weeklyStore(careerID).snapshot(),weekly.phase == .acknowledged {
                return try continuation(careerID).settle(weekly)
            }
            let source = try continuation(careerID).snapshot()
            if source?.phase == .staged,let current = try match.snapshot(),current.acknowledged,
               current.intent.careerID == careerID { return try witnessedSource(current) }
            return source
        }
    }
    public func beginMatchObservation() throws -> MatchLookup {
        try locked { try requireLoadCompleted(); try requireWeeklyCompleted(); return try match.beginObservation() }
    }
    public func observeMatch(_ lookup: MatchLookup, data: Data?) throws -> MatchObservation {
        try locked { try requireLoadCompleted(); try requireWeeklyCompleted(); return try match.observe(lookup, receiptData: data) }
    }
    public func acknowledgeMatch(_ observation: MatchObservation, authorize: @escaping () throws -> Void) throws {
        try locked {
            try requireLoadCompleted()
            try requireWeeklyCompleted()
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
            try requireWeeklyCompleted()
            guard let current = try match.snapshot(), current.intent == intent, current.revision == revision,
                  !current.acknowledged else { throw JournalFailure.mismatchedIntent }
            try consume()
        }
    }
    private func weeklyStore(_ careerID:Int) throws -> NativeWeeklyContinuation {
        try NativeWeeklyContinuation(directory:directory,scope:scope,careerID:careerID)
    }
    private func witnessedWeekly(_ current:WeeklyJournalSnapshot) throws -> NativeWeeklySource {
        let result = try weeklyStore(current.intent.careerID).witness(current)
        _ = try continuation(current.intent.careerID).settle(result)
        return result
    }
    private func requireWeeklyCompleted() throws {
        if let current = try weekly.snapshot() {
            guard current.acknowledged else { throw JournalFailure.pendingOutcome }
            _ = try witnessedWeekly(current)
        }
    }
    private func requireMatchCompleted() throws {
        if let current = try match.snapshot() {
            guard current.acknowledged else { throw JournalFailure.pendingOutcome }
            _ = try witnessedSource(current)
        }
    }
    public func weeklySnapshot() throws -> WeeklyJournalSnapshot? {
        try locked {
            let current = try weekly.snapshot()
            if let current,current.acknowledged { _ = try witnessedWeekly(current) }
            return current
        }
    }
    public func requireWeeklyStageAvailable() throws {
        try locked { try requireLoadCompleted();try requireMatchCompleted() }
    }
    public func weeklySource(careerID:Int) throws -> NativeWeeklySource? {
        try locked {
            let existing = try weeklyStore(careerID).snapshot()
            if existing?.phase == .staged,let current = try weekly.snapshot(),current.acknowledged,
               current.intent.careerID == careerID { return try witnessedWeekly(current) }
            if let existing,existing.phase == .acknowledged { _ = try continuation(careerID).settle(existing) }
            return existing
        }
    }
    public func beginWeekly(_ intent:WeeklyIntent) throws -> WeeklyJournalSnapshot {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted()
            guard intent.scope == scope,let source = try continuation(intent.careerID).snapshot(),source.phase == .due,
                  source.acknowledgementRevision != nil,source.intent.operationID == intent.sourceMatchOperationID,
                  intent.expectedVersion >= source.intent.expectedVersion + 1,
                  try weeklyStore(intent.careerID).snapshot() == nil else { throw JournalFailure.pendingOutcome }
            try weekly.begin(intent)
            guard let created = try weekly.snapshot(),created.intent == intent,!created.acknowledged else { throw JournalFailure.persistenceFailed };return created
        }
    }
    public func authorizeWeeklyDispatch(intent:WeeklyIntent,revision:Int,consume:()throws->Void) throws {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted()
            guard let current = try weekly.snapshot(),!current.acknowledged,current.intent == intent,current.revision == revision,
                  let source = try continuation(intent.careerID).snapshot(),source.phase == .due,
                  source.intent.operationID == intent.sourceMatchOperationID else { throw JournalFailure.mismatchedIntent }
            try consume()
        }
    }
    public func beginWeeklyObservation() throws -> WeeklyLookup {
        try locked { try requireLoadCompleted();try requireMatchCompleted();return try weekly.beginObservation() }
    }
    public func observeWeekly(_ lookup:WeeklyLookup,data:Data?) throws -> WeeklyObservation {
        try locked { try requireLoadCompleted();try requireMatchCompleted();return try weekly.observe(lookup,receiptData:data) }
    }
    public func acknowledgeWeekly(_ observation:WeeklyObservation,authorize:@escaping ()throws->Void) throws {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted()
            guard let pending = try weekly.snapshot(),!pending.acknowledged,
                  let source = try continuation(pending.intent.careerID).snapshot(),source.phase == .due,
                  source.intent.operationID == pending.intent.sourceMatchOperationID else { throw JournalFailure.mismatchedIntent }
            let retained = try weeklyStore(pending.intent.careerID)
            try weekly.acknowledge(observation) {
                try authorize();try retained.stage(intent:pending.intent,observation:observation);try authorize()
            }
            guard let acknowledged = try weekly.snapshot(),acknowledged.acknowledged,acknowledged.intent == pending.intent,
                  acknowledged.revision == observation.revision + 1 else { throw JournalFailure.mismatchedIntent }
            _ = try witnessedWeekly(acknowledged)
        }
    }
}
