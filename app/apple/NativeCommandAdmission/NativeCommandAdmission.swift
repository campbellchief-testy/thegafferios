import Foundation

// Load, first friendly, weekly settlement and Club Decisions share this admission before journal locks.
// No async operation or network request is permitted inside these synchronous closures.
public final class NativeCommandAdmission: LoadJournalAdmission {
    private let file: AtomicJournalFile
    private let directory: URL
    public let scope: JournalScope
    private let match: MatchJournal
    private let weekly: WeeklyJournal
    private let decision: DecisionJournal
    private let review: OfferReviewJournal

    public init(directory: URL, scope: JournalScope) throws {
        self.directory = directory; self.scope = scope
        let shared = try AtomicJournalFile(root: directory, key: "command-admission-v1-" + scope.storageKey)
        file = shared
        match = try shared.locked { try MatchJournal(root: directory, scope: scope) }
        weekly = try shared.locked { try WeeklyJournal(root:directory,scope:scope) }
        decision = try shared.locked { try DecisionJournal(root:directory,scope:scope) }
        review = try shared.locked { try OfferReviewJournal(root:directory,scope:scope) }
    }
    public func locked<T>(_ action: () throws -> T) throws -> T { try file.locked(action) }

    // Called by LoadJournal.prepare while shared admission and its own load-file lock are held.
    public func validateNewLoad() throws {
        try requireReviewCompleted();try requireDecisionCompleted()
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
            try requireReviewCompleted();try requireDecisionCompleted()
            if let old = try match.snapshot(),old.acknowledged { _ = try witnessedSource(old) }
            let cycles=try cycle(intent.careerID)
            let previous=try activeCycle(intent.careerID)
            if [-3,-2,-1].contains(intent.fixtureIndex) { try requireNextMatchLocked(careerID:intent.careerID,expectedVersion:intent.expectedVersion,targetFixtureIndex:intent.fixtureIndex) }
            else { guard previous == nil,try continuation(intent.careerID).snapshot() == nil else { throw JournalFailure.pendingOutcome } }
            try cycles.prepare(intent:intent,expectedPredecessor:previous)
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
    private func cycle(_ careerID:Int)throws->NativeCareerCycle { try NativeCareerCycle(directory:directory,scope:scope,careerID:careerID) }
    private func activeCycle(_ careerID:Int)throws->NativeCareerCyclePointer? { try cycle(careerID).importLegacy() }
    private func continuation(_ careerID: Int,operationID:String? = nil) throws -> NativeJourneyContinuation {
        let operation=try operationID ?? activeCycle(careerID)?.identity.sourceOperationID
        return try NativeJourneyContinuation(directory:directory,scope:scope,careerID:careerID,retainedOperationID:operation)
    }
    private func witnessedSource(_ current: MatchJournalSnapshot) throws -> NativeJourneySource {
        let cycles=try cycle(current.intent.careerID)
        if let retained=try cycles.retainedMatch(operationID:current.intent.operationID) {
            if retained.phase != .staged {
                let value=try continuation(current.intent.careerID,operationID:current.intent.operationID).witness(current)
                _=try cycles.publish(operationID:current.intent.operationID);return value
            }
            let value=try cycles.witness(current);_=try cycles.publish(operationID:current.intent.operationID);return value
        }
        let legacy=try NativeJourneyContinuation(directory:directory,scope:scope,careerID:current.intent.careerID)
        _=try legacy.witness(current)
        guard let pointer=try cycles.importLegacy(),pointer.identity.sourceOperationID==current.intent.operationID,
              let value=try cycles.retainedMatch(operationID:current.intent.operationID) else { throw JournalFailure.mismatchedIntent }
        return value
    }
    public func requireNextMatch(careerID:Int,expectedVersion:Int,targetFixtureIndex:Int = -3)throws {
        try locked { _=try requireNextMatchLocked(careerID:careerID,expectedVersion:expectedVersion,targetFixtureIndex:targetFixtureIndex) }
    }
    @discardableResult private func requireNextMatchLocked(careerID:Int,expectedVersion:Int,targetFixtureIndex:Int)throws->[NativeJourneySource] {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted()
            return try requireNextSourceLocked(careerID:careerID,expectedVersion:expectedVersion,targetFixtureIndex:targetFixtureIndex)
    }
    public func nextMatchSources(careerID:Int,expectedVersion:Int,targetFixtureIndex:Int)throws->[NativeJourneySource] {
        try locked {
            try requireNextMatchLocked(careerID:careerID,expectedVersion:expectedVersion,targetFixtureIndex:targetFixtureIndex)
        }
    }
    @discardableResult private func requireNextSourceLocked(careerID:Int,expectedVersion:Int,targetFixtureIndex:Int)throws->[NativeJourneySource] {
            let prior:Int
            switch targetFixtureIndex { case -3:prior = -4;case -2:prior = -3;case -1:prior = -2;default:throw JournalFailure.invalidIntent }
            guard let active=try activeCycle(careerID),let source=try continuation(careerID).snapshot(),source.phase == .settled,
                  source.intent.fixtureIndex == prior,active.identity.sourceOperationID==source.intent.operationID,
                  let finance=try weeklyStore(careerID).snapshot(),finance.phase == .acknowledged,
                  finance.intent.sourceMatchOperationID==source.intent.operationID,
                  source.weekly?.operationID==finance.intent.operationID,source.weekly?.intentDigest==finance.intent.digest,
                  source.weekly?.acknowledgementRevision==finance.acknowledgementRevision else { throw JournalFailure.pendingOutcome }
            let latest=try decisionStore(careerID).latest()
            var currentDecision:NativeDecisionSource?
            var historicalDecision:NativeDecisionSource?
            if let latest {
                if latest.intent.sourceMatchOperationID==source.intent.operationID {
                    guard latest.intent.weeklyOperationID==finance.intent.operationID else { throw JournalFailure.mismatchedIntent }
                    currentDecision=latest
                } else {
                    guard latest.intent.expectedVersion+1<=source.intent.expectedVersion else { throw JournalFailure.mismatchedIntent }
                    historicalDecision=latest
                }
            }
            let financialVersion=(currentDecision?.intent.expectedVersion ?? finance.intent.expectedVersion)+1
            let version=try reviewedVersionLocked(careerID:careerID,financialVersion:financialVersion)
            guard expectedVersion==version else { throw JournalFailure.mismatchedIntent }
            if targetFixtureIndex == -3 {
                guard historicalDecision==nil else { throw JournalFailure.mismatchedIntent }
                return [source]
            }
            let cycles=try cycle(careerID)
            let expectedIndices = targetFixtureIndex == -2 ? [-4]:[-3,-4]
            let predecessors=try cycles.predecessors(of:active,count:expectedIndices.count)
            var history:[NativeJourneySource]=[]
            for (predecessor,index) in zip(predecessors,expectedIndices) {
                guard let earlier=try cycles.retainedMatch(operationID:predecessor.identity.sourceOperationID),
                      earlier.intent.fixtureIndex==index,earlier.phase == .settled,
                      let originalWeekly=try weeklyStore(careerID,sourceOperationID:earlier.intent.operationID).snapshot(),originalWeekly.phase == .acknowledged,
                      earlier.weekly?.operationID==originalWeekly.intent.operationID,earlier.weekly?.intentDigest==originalWeekly.intent.digest,
                      earlier.weekly?.acknowledgementRevision==originalWeekly.acknowledgementRevision else { throw JournalFailure.mismatchedIntent }
                history.append(earlier)
            }
            if let historicalDecision {
                guard let predecessor=history.first(where:{$0.intent.operationID==historicalDecision.intent.sourceMatchOperationID}),
                      predecessor.weekly?.operationID==historicalDecision.intent.weeklyOperationID else { throw JournalFailure.mismatchedIntent }
            }
            return history.reversed()+[source]
    }
    public func cycleStage(careerID:Int)throws->NativeCycleStage {
        try locked {
            var pending:[NativeCyclePending]=[]
            if let value=try LoadJournal.readSnapshot(directory:directory,scope:scope),value.blocksNewIntent { pending.append(try NativeCyclePending(scope:scope,family:.load,careerID:value.intent.careerID)) }
            if let value=try match.snapshot(),!value.acknowledged { pending.append(try NativeCyclePending(scope:scope,family:.match,careerID:value.intent.careerID)) }
            if let value=try weekly.snapshot(),!value.acknowledged { pending.append(try NativeCyclePending(scope:scope,family:.weekly,careerID:value.intent.careerID)) }
            if let value=try decision.snapshot(),!value.acknowledged { pending.append(try NativeCyclePending(scope:scope,family:.decision,careerID:value.intent.careerID)) }
            if let value=try review.snapshot(),!value.acknowledged { pending.append(try NativeCyclePending(scope:scope,family:.offerReview,careerID:value.intent.careerID)) }
            if !pending.isEmpty { return try NativeCareerCycleResolver.resolve(scope:scope,careerID:careerID,active:nil,match:nil,weekly:nil,decision:nil,pending:pending) }
            try requireMatchCompleted();try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted()
            let active=try activeCycle(careerID)
            return try NativeCareerCycleResolver.resolve(scope:scope,careerID:careerID,active:active,match:continuation(careerID).snapshot(),weekly:weeklyStore(careerID).snapshot(),decision:decisionStore(careerID).latest(),pending:[],review:reviewSourceLocked(careerID:careerID))
        }
    }
    public func journeySource(careerID: Int) throws -> NativeJourneySource? {
        try locked {
            if let current=try match.snapshot(),current.acknowledged,current.intent.careerID==careerID { _=try witnessedSource(current) }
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
        try locked { try requireLoadCompleted(); try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted(); return try match.beginObservation() }
    }
    public func observeMatch(_ lookup: MatchLookup, data: Data?) throws -> MatchObservation {
        try locked { try requireLoadCompleted(); try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted(); return try match.observe(lookup, receiptData: data) }
    }
    public func acknowledgeMatch(_ observation: MatchObservation, authorize: @escaping () throws -> Void) throws {
        try locked {
            try requireLoadCompleted()
            try requireWeeklyCompleted()
            try requireReviewCompleted();try requireDecisionCompleted()
            guard let pending = try match.snapshot(),!pending.acknowledged else { throw JournalFailure.mismatchedIntent }
            if [-3,-2,-1].contains(pending.intent.fixtureIndex) { try requireNextSourceLocked(careerID:pending.intent.careerID,expectedVersion:pending.intent.expectedVersion,targetFixtureIndex:pending.intent.fixtureIndex) }
            let cycles=try cycle(pending.intent.careerID)
            if pending.intent.fixtureIndex == -4,try cycles.active()==nil { try cycles.prepare(intent:pending.intent,expectedPredecessor:nil) }
            let previous=try cycles.requirePredecessor(pending.intent)
            let source=try previous == nil ? NativeJourneyContinuation(directory:directory,scope:scope,careerID:pending.intent.careerID):continuation(pending.intent.careerID,operationID:pending.intent.operationID)
            try match.acknowledge(observation) {
                try authorize()
                if previous == nil { try source.stage(intent:pending.intent,observation:observation) }
                try cycles.stage(intent:pending.intent,observation:observation,expectedPredecessor:previous)
                // Persisting the source can take time; recheck the synchronous view fence before match ack.
                try authorize()
            }
            guard let acknowledged = try match.snapshot(),acknowledged.acknowledged,
                  acknowledged.intent == pending.intent,acknowledged.revision == observation.revision + 1 else { throw JournalFailure.mismatchedIntent }
            if previous == nil { _=try source.witness(acknowledged) }
            _ = try witnessedSource(acknowledged)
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
            try requireReviewCompleted();try requireDecisionCompleted()
            guard let current = try match.snapshot(), current.intent == intent, current.revision == revision,
                  !current.acknowledged else { throw JournalFailure.mismatchedIntent }
            _=try cycle(intent.careerID).requirePredecessor(intent)
            if [-3,-2,-1].contains(intent.fixtureIndex) { try requireNextSourceLocked(careerID:intent.careerID,expectedVersion:intent.expectedVersion,targetFixtureIndex:intent.fixtureIndex) }
            try consume()
        }
    }
    private func weeklyStore(_ careerID:Int,sourceOperationID:String? = nil) throws -> NativeWeeklyContinuation {
        let operation=try sourceOperationID ?? activeCycle(careerID)?.identity.sourceOperationID
        return try NativeWeeklyContinuation(directory:directory,scope:scope,careerID:careerID,retainedSourceMatchOperationID:operation)
    }
    private func witnessedWeekly(_ current:WeeklyJournalSnapshot) throws -> NativeWeeklySource {
        let result = try weeklyStore(current.intent.careerID,sourceOperationID:current.intent.sourceMatchOperationID).witness(current)
        _ = try continuation(current.intent.careerID,operationID:current.intent.sourceMatchOperationID).settle(result)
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
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireReviewCompleted();try requireDecisionCompleted() }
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
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted()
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
            try requireReviewCompleted();try requireDecisionCompleted()
            guard let current = try weekly.snapshot(),!current.acknowledged,current.intent == intent,current.revision == revision,
                  let source = try continuation(intent.careerID).snapshot(),source.phase == .due,
                  source.intent.operationID == intent.sourceMatchOperationID else { throw JournalFailure.mismatchedIntent }
            try consume()
        }
    }
    public func beginWeeklyObservation() throws -> WeeklyLookup {
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireReviewCompleted();try requireDecisionCompleted();return try weekly.beginObservation() }
    }
    public func observeWeekly(_ lookup:WeeklyLookup,data:Data?) throws -> WeeklyObservation {
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireReviewCompleted();try requireDecisionCompleted();return try weekly.observe(lookup,receiptData:data) }
    }
    public func acknowledgeWeekly(_ observation:WeeklyObservation,authorize:@escaping ()throws->Void) throws {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted()
            try requireReviewCompleted();try requireDecisionCompleted()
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
    private func decisionStore(_ careerID:Int)throws->NativeDecisionContinuation{
        try NativeDecisionContinuation(directory:directory,scope:scope,careerID:careerID)
    }
    private func witnessedDecision(_ current:DecisionJournalSnapshot)throws->NativeDecisionSource{
        let store=try decisionStore(current.intent.careerID)
        let source=try store.witness(current)
        return try store.publish(source)
    }
    private func requireDecisionCompleted()throws{
        if let current=try decision.snapshot(){
            guard current.acknowledged else{throw JournalFailure.pendingOutcome};_=try witnessedDecision(current)
        }
    }
    private func requireDecisionSources(_ intent:DecisionIntent)throws{
        guard intent.scope==scope,let source=try weeklyStore(intent.careerID).snapshot(),source.phase == .acknowledged,
              source.intent.sourceMatchOperationID==intent.sourceMatchOperationID,source.intent.operationID==intent.weeklyOperationID,
              intent.expectedVersion>=source.intent.expectedVersion+1,
              let matchSource=try continuation(intent.careerID).snapshot(),matchSource.phase == .settled,
              matchSource.weekly?.operationID==source.intent.operationID else{throw JournalFailure.mismatchedIntent}
        if let prior=try decisionStore(intent.careerID).latest(){
            guard intent.expectedVersion>=prior.intent.expectedVersion+1 else{throw JournalFailure.mismatchedIntent}
        }
        let financial=try financialContextLocked(careerID:intent.careerID)
        guard intent.expectedVersion == (try reviewedVersionLocked(careerID:intent.careerID,financialVersion:financial.version)) else { throw JournalFailure.mismatchedIntent }
    }
    public func decisionSnapshot()throws->DecisionJournalSnapshot?{
        try locked{let current=try decision.snapshot();if let current,current.acknowledged{_=try witnessedDecision(current)};return current}
    }
    public func decisionSource(careerID:Int)throws->NativeDecisionSource?{
        try locked{
            if let current=try decision.snapshot(),current.acknowledged,current.intent.careerID==careerID{_=try witnessedDecision(current)}
            let source=try decisionStore(careerID).latest()
            guard source?.intent.sourceMatchOperationID == (try activeCycle(careerID))?.identity.sourceOperationID else { return nil }
            return source
        }
    }
    public func requireDecisionStageAvailable()throws{
        try locked{try requireReviewCompleted();try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted()}
    }
    public func beginDecision(_ intent:DecisionIntent)throws->DecisionJournalSnapshot{
        try locked{
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireReviewCompleted();try requireDecisionCompleted();try requireDecisionSources(intent)
            guard try decisionStore(intent.careerID).operation(intent.operationID)==nil else{throw JournalFailure.pendingOutcome}
            try decision.begin(intent)
            guard let current=try decision.snapshot(),!current.acknowledged,current.intent==intent else{throw JournalFailure.persistenceFailed};return current
        }
    }
    public func authorizeDecisionDispatch(intent:DecisionIntent,revision:Int,consume:()throws->Void)throws{
        try locked{
            try requireReviewCompleted();try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionSources(intent)
            guard let current=try decision.snapshot(),!current.acknowledged,current.intent==intent,current.revision==revision else{throw JournalFailure.mismatchedIntent};try consume()
        }
    }
    public func beginDecisionObservation()throws->DecisionLookup{
        try locked{try requireReviewCompleted();try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();return try decision.beginObservation()}
    }
    public func observeDecision(_ lookup:DecisionLookup,data:Data?)throws->DecisionObservation{
        try locked{try requireReviewCompleted();try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();return try decision.observe(lookup,receiptData:data)}
    }
    public func acknowledgeDecision(_ observation:DecisionObservation,authorize:@escaping ()throws->Void)throws{
        try locked{
            try requireReviewCompleted();try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted()
            guard let pending=try decision.snapshot(),!pending.acknowledged else{throw JournalFailure.mismatchedIntent};try requireDecisionSources(pending.intent)
            let store=try decisionStore(pending.intent.careerID)
            try decision.acknowledge(observation){try authorize();try store.stage(intent:pending.intent,observation:observation);try authorize()}
            guard let current=try decision.snapshot(),current.acknowledged,current.intent==pending.intent,current.revision==observation.revision+1 else{throw JournalFailure.mismatchedIntent}
            _=try witnessedDecision(current)
        }
    }
    private func reviewStore(_ careerID:Int)throws->NativeOfferReviewContinuation {
        try NativeOfferReviewContinuation(directory:directory,scope:scope,careerID:careerID)
    }
    private func witnessedReview(_ current:OfferReviewJournalSnapshot)throws->NativeOfferReviewSource {
        let store=try reviewStore(current.intent.careerID),source=try store.witness(current)
        try validateReviewSourceLocked(source)
        return try store.publish(source)
    }
    private func requireReviewCompleted()throws {
        if let current=try review.snapshot() { guard current.acknowledged else { throw JournalFailure.pendingOutcome };_=try witnessedReview(current) }
    }
    // Read exact immutable ancestors, never infer an old source from a low version alone.
    private func historicalSourceLocked(careerID:Int,operationID:String,weeklyID:String)throws->NativeJourneySource {
        guard let active=try activeCycle(careerID),let current=try continuation(careerID).snapshot() else { throw JournalFailure.mismatchedIntent }
        let count:Int
        switch current.intent.fixtureIndex { case -4:count=0;case -3:count=1;case -2:count=2;case -1:count=3;default:throw JournalFailure.mismatchedIntent }
        guard count>0 else { throw JournalFailure.mismatchedIntent }
        let previous=try cycle(careerID).predecessors(of:active,count:count)
        var found:NativeJourneySource?
        for (offset,pointer) in previous.enumerated() {
            guard let source=try cycle(careerID).retainedMatch(operationID:pointer.identity.sourceOperationID),source.phase == .settled,
                  source.intent.fixtureIndex==current.intent.fixtureIndex-offset-1,
                  let finance=try weeklyStore(careerID,sourceOperationID:source.intent.operationID).snapshot(),finance.phase == .acknowledged,
                  source.weekly?.operationID==finance.intent.operationID,source.weekly?.intentDigest==finance.intent.digest,
                  source.weekly?.acknowledgementRevision==finance.acknowledgementRevision else { throw JournalFailure.mismatchedIntent }
            if source.intent.operationID==operationID,finance.intent.operationID==weeklyID { found=source }
        }
        guard let found else { throw JournalFailure.mismatchedIntent };return found
    }
    private func financialContextLocked(careerID:Int)throws->NativeOfferReviewFinancialContext {
        guard let source=try continuation(careerID).snapshot(),source.phase == .settled,
              let finance=try weeklyStore(careerID).snapshot(),finance.phase == .acknowledged,
              source.weekly?.operationID==finance.intent.operationID,source.weekly?.intentDigest==finance.intent.digest,
              source.weekly?.acknowledgementRevision==finance.acknowledgementRevision else { throw JournalFailure.pendingOutcome }
        var version=finance.intent.expectedVersion+1,decisionID:String?
        if let decision=try decisionStore(careerID).latest() {
            if decision.intent.sourceMatchOperationID==source.intent.operationID {
                guard decision.intent.weeklyOperationID==finance.intent.operationID else { throw JournalFailure.mismatchedIntent }
                version=decision.intent.expectedVersion+1;decisionID=decision.intent.operationID
            } else {
                _=try historicalSourceLocked(careerID:careerID,operationID:decision.intent.sourceMatchOperationID,weeklyID:decision.intent.weeklyOperationID)
                guard decision.intent.expectedVersion+1<=source.intent.expectedVersion else { throw JournalFailure.mismatchedIntent }
            }
        }
        return NativeOfferReviewFinancialContext(sourceMatchOperationID:source.intent.operationID,weeklyOperationID:finance.intent.operationID,version:version,decisionOperationID:decisionID)
    }
    private func validateReviewSourceLocked(_ value:NativeOfferReviewSource)throws {
        let intent=value.intent
        guard intent.scope==scope,let source=try cycle(intent.careerID).retainedMatch(operationID:intent.sourceMatchOperationID),source.phase == .settled,
              let finance=try weeklyStore(intent.careerID,sourceOperationID:intent.sourceMatchOperationID).snapshot(),finance.phase == .acknowledged,
              finance.intent.operationID==intent.weeklyOperationID,source.weekly?.operationID==finance.intent.operationID,
              source.weekly?.intentDigest==finance.intent.digest,source.weekly?.acknowledgementRevision==finance.acknowledgementRevision else { throw JournalFailure.mismatchedIntent }
        if let decisionID=value.financialDecisionOperationID {
            guard let decision=try decisionStore(intent.careerID).operation(decisionID),decision.acknowledged,
                  decision.intent.sourceMatchOperationID==intent.sourceMatchOperationID,decision.intent.weeklyOperationID==intent.weeklyOperationID,
                  decision.intent.expectedVersion+1==intent.expectedVersion else { throw JournalFailure.mismatchedIntent }
        } else { guard intent.expectedVersion==finance.intent.expectedVersion+1 else { throw JournalFailure.mismatchedIntent } }
    }
    private func reviewSourceLocked(careerID:Int)throws->NativeOfferReviewSource? {
        guard let value=try reviewStore(careerID).latest() else { return nil }
        try validateReviewSourceLocked(value)
        guard let current=try continuation(careerID).snapshot() else { throw JournalFailure.mismatchedIntent }
        if value.intent.sourceMatchOperationID==current.intent.operationID { return value }
        _=try historicalSourceLocked(careerID:careerID,operationID:value.intent.sourceMatchOperationID,weeklyID:value.intent.weeklyOperationID)
        guard value.intent.expectedVersion+1<=current.intent.expectedVersion else { throw JournalFailure.mismatchedIntent };return nil
    }
    private func reviewedVersionLocked(careerID:Int,financialVersion:Int)throws->Int {
        guard let value=try reviewSourceLocked(careerID:careerID) else { return financialVersion }
        if value.intent.expectedVersion+1<=financialVersion { return financialVersion }
        guard value.intent.expectedVersion==financialVersion else { throw JournalFailure.mismatchedIntent };return value.intent.expectedVersion+1
    }
    public func reviewFinancialContext(careerID:Int)throws->NativeOfferReviewFinancialContext {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted();try requireReviewCompleted()
            let context=try financialContextLocked(careerID:careerID)
            guard try reviewedVersionLocked(careerID:careerID,financialVersion:context.version)==context.version else { throw JournalFailure.pendingOutcome };return context
        }
    }
    public func offerReviewSnapshot()throws->OfferReviewJournalSnapshot? {
        try locked { let value=try review.snapshot();if let value,value.acknowledged { _=try witnessedReview(value) };return value }
    }
    public func offerReviewSource(careerID:Int)throws->NativeOfferReviewSource? {
        try locked { try requireReviewCompleted();return try reviewSourceLocked(careerID:careerID) }
    }
    public func requireOfferReviewStageAvailable()throws {
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted() }
    }
    private func requireReviewSources(_ intent:OfferReviewIntent)throws->NativeOfferReviewFinancialContext {
        let context=try financialContextLocked(careerID:intent.careerID)
        guard intent.scope==scope,intent.sourceMatchOperationID==context.sourceMatchOperationID,intent.weeklyOperationID==context.weeklyOperationID,
              intent.expectedVersion==context.version,try reviewedVersionLocked(careerID:intent.careerID,financialVersion:context.version)==context.version else { throw JournalFailure.mismatchedIntent };return context
    }
    public func beginOfferReview(_ intent:OfferReviewIntent)throws->OfferReviewJournalSnapshot {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted();try requireReviewCompleted()
            _=try requireReviewSources(intent)
            guard try reviewStore(intent.careerID).operation(intent.operationID)==nil else { throw JournalFailure.pendingOutcome }
            try review.begin(intent)
            guard let value=try review.snapshot(),!value.acknowledged,value.intent==intent else { throw JournalFailure.persistenceFailed };return value
        }
    }
    public func authorizeOfferReviewDispatch(intent:OfferReviewIntent,revision:Int,consume:()throws->Void)throws {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted()
            guard let value=try review.snapshot(),!value.acknowledged,value.intent==intent,value.revision==revision else { throw JournalFailure.mismatchedIntent }
            _=try requireReviewSources(intent);try consume()
        }
    }
    public func beginOfferReviewObservation()throws->OfferReviewLookup {
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted();return try review.beginObservation() }
    }
    public func observeOfferReview(_ lookup:OfferReviewLookup,data:Data?)throws->OfferReviewObservation {
        try locked { try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted();return try review.observe(lookup,receiptData:data) }
    }
    public func acknowledgeOfferReview(_ observation:OfferReviewObservation,authorize:@escaping ()throws->Void)throws {
        try locked {
            try requireLoadCompleted();try requireMatchCompleted();try requireWeeklyCompleted();try requireDecisionCompleted()
            guard let pending=try review.snapshot(),!pending.acknowledged else { throw JournalFailure.mismatchedIntent }
            let context=try requireReviewSources(pending.intent),store=try reviewStore(pending.intent.careerID)
            try review.acknowledge(observation) { try authorize();try store.stage(intent:pending.intent,observation:observation,financialDecisionOperationID:context.decisionOperationID);try authorize() }
            guard let value=try review.snapshot(),value.acknowledged,value.intent==pending.intent,value.revision==observation.revision+1 else { throw JournalFailure.mismatchedIntent }
            _=try witnessedReview(value)
        }
    }
}
