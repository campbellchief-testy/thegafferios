import Foundation

internal struct LocalBackendReply {
    enum Status {case completed,alreadyCompleted}
    let status:Status
    let record:LocalCareerRecord
    let outcome:LocalBackendOutcome
    let reference:LocalCareerReference
    let originalExpectedAccountRevision:Int64
    let reservedAccountRevision:Int64
    let publishedAccountRevision:Int64
    let observedAccountRevision:Int64
}

/// Paid Load observation, not a game/weekly receipt or reconstructed ownership proof.
internal struct LocalBackendPaidLoadReply {
    enum Status {case completed,alreadyCompleted}
    let status:Status
    let capture:SQLiteStoreCapture
    let record:LocalCareerRecord
    let originalExpectedAccountRevision:Int64
    let completedAccountRevision:Int64
}

/// Native session-owned coordinator; authorize is supplied by that session at every publication boundary.
internal final class LocalBackendAuthority {
    private let store:LocalSQLiteGameStore
    private let catalogue:LocalCountryCatalogue
    private let factory:LocalWorldFactory
    private let context:LocalBackendRuleContext
    private let operationLock=NSRecursiveLock()
    private final class GameAttempt {
        let prepared:SQLitePreparedCommit,evidence:SQLiteUncertainAttempt
        let reservationRetryEligible:Bool
        init(prepared:SQLitePreparedCommit,reservationRetryEligible:Bool)throws {
            self.prepared=prepared;self.reservationRetryEligible=reservationRetryEligible
            evidence = .mutation(source:prepared.proofSource,command:prepared.command,result:prepared.result,reference:try prepared.expectedReference())
        }
    }
    private var gameAttempt:GameAttempt?
    private var executingMutation=false
    private let deletionAttempt=LocalCareerDeletionAttemptState()
    private let clock:()->Date
    private final class PaidLoadAttempt {
        let source:SQLiteStoreCapture,target:LocalCareerReference,prepared:SQLitePreparedLoad
        init(source:SQLiteStoreCapture,target:LocalCareerReference,prepared:SQLitePreparedLoad){self.source=source;self.target=target;self.prepared=prepared}
    }
    private var paidLoadAttempt:PaidLoadAttempt?
    private var executingPaidLoad=false
    var hasUnresolvedPaidLoad:Bool {
        operationLock.lock();defer{operationLock.unlock()};return paidLoadAttempt != nil || executingPaidLoad
    }
    var hasUnresolvedGameOperation:Bool {
        operationLock.lock();defer{operationLock.unlock()};return gameAttempt != nil
    }
    /// Capability/error disposition only; it neither proves completion nor clears any attempt.
    var hasUnresolvedFrontendOperation:Bool {
        operationLock.lock();defer{operationLock.unlock()}
        return gameAttempt != nil || deletionAttempt.value != nil || paidLoadAttempt != nil || executingPaidLoad
    }
    init(store:LocalSQLiteGameStore,catalogue:LocalCountryCatalogue,factory:LocalWorldFactory,context:LocalBackendRuleContext,clock:@escaping()->Date = {Date()}){self.store=store;self.catalogue=catalogue;self.factory=factory;self.context=context;self.clock=clock}
    private func requireCertain(allowExecutingLoad:Bool=false)throws {
        guard deletionAttempt.value == nil else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
        try requireGameCertain(allowExecutingLoad:allowExecutingLoad)
    }
    private func requireGameCertain(allowExecutingLoad:Bool=false)throws {
        guard paidLoadAttempt == nil,allowExecutingLoad || !executingPaidLoad else{throw LocalBackendFailure.unavailable}
        guard gameAttempt == nil else{throw LocalBackendFailure.unavailable}
    }
    private func enterMutation()throws {
        guard !executingMutation else{throw LocalBackendFailure.unavailable}
        executingMutation=true
    }
    private func reply(_ proof:SQLiteOwnedBackendOperation,_ status:LocalBackendReply.Status,authorize:()throws->Void)throws->LocalBackendReply {
        try authorize();try store.requireOwnedBackendCurrent(proof)
        return LocalBackendReply(status:status,record:proof.record,outcome:proof.outcome,reference:proof.reference,originalExpectedAccountRevision:proof.command.reservedRevision-1,reservedAccountRevision:proof.command.reservedRevision,publishedAccountRevision:proof.publishedAccountRevision,observedAccountRevision:proof.observedAccountRevision)
    }
    /// operationID is exactly the native reserved-revision candidate key, not a UUID or ownership token.
    func perform(careerID:String,operationID:String,expectedAccountRevision:Int64,request:LocalBackendRequest,authorize:()throws->Void)throws->LocalBackendReply {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        return try performCore(careerID:careerID,operationID:operationID,expectedAccountRevision:expectedAccountRevision,request:request,authorize:authorize)
    }
    private func performCore(careerID:String,operationID:String,expectedAccountRevision:Int64,request:LocalBackendRequest,authorize:()throws->Void)throws->LocalBackendReply {
        try authorize();try requireCertain()
        guard expectedAccountRevision>=1,expectedAccountRevision<=LocalStoreCodec.maximumRevision-2,
              operationID == (try LocalBackendOperationCodec.operationKey(careerID:careerID,reservedRevision:expectedAccountRevision+1))else{throw LocalBackendFailure.invalidRequest}
        // Roundtrip the closed parser before any game computation/reservation, including recovery-relevant inputs.
        let value=try LocalBackendOperationCodec.request(request),typed=try LocalBackendOperationCodec.request(value)
        _=try LocalStoreCodec.bytes(value,maximumBytes:LocalCareerRecord.detailLimit)
        if let prior=try store.ownedBackendOperation(careerID:careerID,operationID:operationID) {
            guard prior.descriptor.context == context,try LocalBackendOperationCodec.request(prior.descriptor.request) == value else{throw LocalBackendFailure.conflict}
            switch typed {
            case .createNamed,.adoptLegacy,.legacyContinuation:
                guard try prior.descriptor.intent == GameDataBundle.hash(LocalStoreCodec.bytes(value,maximumBytes:LocalCareerRecord.detailLimit))else{throw LocalBackendFailure.conflict}
            default:break
            }
            if case let .manualSave(name,savedAt)=typed {
                guard case let .manualSave(originalName,originalDate)=prior.descriptor.request,LocalNamedManualSaves.sameName(name,originalName),savedAt == originalDate else{throw LocalBackendFailure.conflict}
            }
            return try reply(prior,.alreadyCompleted,authorize:authorize)
        }
        let capture:SQLiteStoreCapture,current:SQLiteOwnedBackendOperation?,sourceRecord:LocalCareerRecord?
        if typed.creationArguments != nil {
            capture=try store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
            guard capture.account.pending == nil,!capture.account.careers.contains(where:{$0.careerID == careerID})else{throw LocalBackendFailure.conflict}
            current=nil;sourceRecord=nil
        }else if case let .adoptLegacy(expected)=typed {
            capture=try store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
            guard capture.account.pending == nil else{throw LocalLegacyContinuation.Failure.originalRecoveryRequired}
            sourceRecord=try store.legacyAdoptionSource(capture:capture,expected:expected);current=nil
        }else{
            capture=try store.readForAction(careerID:careerID,expectedAccountRevision:expectedAccountRevision)
            current=try store.currentBackend(capture:capture)
            guard let current,current.descriptor.context == context else{throw LocalBackendFailure.incompatibleContext}
            sourceRecord=current.record
        }
        try LocalLegacyContinuation.requireOrdinaryAdmission(request:typed,record:sourceRecord,currentFamily:current?.descriptor.request.family)
        let active=try current.map{try store.activeBackendSources($0)}
        let descriptor=try LocalBackendComputation.descriptor(operationID:operationID,request:typed,context:context,source:sourceRecord)
        _=try LocalBackendOperationCodec.descriptor(descriptor)
        let result=try LocalBackendComputation.compute(careerID:careerID,descriptor:descriptor,source:sourceRecord,current:current,match:active?.match,weekly:active?.weekly,factory:factory,catalogue:catalogue)
        let prepared=try store.preflightBackend(capture:capture,descriptor:descriptor,result:result.record,outcome:result.outcome)
        return try publish(prepared,reserve:true,authorize:authorize)
    }
    /// Reference is an expectation only: Store verifies its exact current owned V1 source under lock.
    func adoptLegacy(careerID:String,operationID:String,expectedAccountRevision:Int64,sourceReference:LocalCareerReference,authorize:()throws->Void)throws->LocalBackendReply {
        try perform(careerID:careerID,operationID:operationID,expectedAccountRevision:expectedAccountRevision,request:.adoptLegacy(sourceReference:sourceReference),authorize:authorize)
    }
    func continueLegacy(careerID:String,operationID:String,expectedAccountRevision:Int64,action:LocalLegacyContinuationAction,authorize:()throws->Void)throws->LocalBackendReply {
        try perform(careerID:careerID,operationID:operationID,expectedAccountRevision:expectedAccountRevision,request:.legacyContinuation(action:action),authorize:authorize)
    }
    /// Explicit native IDs/seed and original labels: no account opening, new ID or grant on retry.
    func createNamed(careerID:String,operationID:String,expectedAccountRevision:Int64,seed:Int64,careerName:String,clubName:String,country:String,authorize:()throws->Void)throws->LocalBackendReply {
        try perform(careerID:careerID,operationID:operationID,expectedAccountRevision:expectedAccountRevision,request:.createNamed(seed:seed,careerName:careerName,clubName:clubName,country:country),authorize:authorize)
    }
    /// Fresh clock capture happens only AFTER checking the retained original request.
    /// Replaying an overwritten name cannot resurrect its old result, even when ancestry still exists.
    func saveNamed(careerID:String,operationID:String,expectedAccountRevision:Int64,slotName:String,authorize:()throws->Void)throws->LocalBackendReply {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        try authorize();try requireCertain();try LocalNamedManualSaves.validateName(slotName)
        guard expectedAccountRevision>=1,expectedAccountRevision<=LocalStoreCodec.maximumRevision-2,
              operationID == (try LocalBackendOperationCodec.operationKey(careerID:careerID,reservedRevision:expectedAccountRevision+1))else{throw LocalBackendFailure.invalidRequest}
        let capture=try store.captureCurrent()
        if let command=capture.account.pending,command.candidateKey == operationID {
            guard command.careerID == careerID,command.reservedRevision == expectedAccountRevision+1 else{throw LocalBackendFailure.conflict}
            let original=try LocalBackendOperationCodec.descriptor(command.input)
            guard original.context == context,case let .manualSave(name,_)=original.request,LocalNamedManualSaves.sameName(name,slotName)else{throw LocalBackendFailure.conflict}
            // finishPending always reuses the original savedAt, source, context and staged bytes.
            return try finishPendingCore(authorize:authorize)
        }
        if let original=try store.ownedBackendOperation(careerID:careerID,operationID:operationID) {
            guard original.descriptor.context == context,case let .manualSave(name,_)=original.descriptor.request,LocalNamedManualSaves.sameName(name,slotName)else{throw LocalBackendFailure.conflict}
            return try reply(original,.alreadyCompleted,authorize:authorize)
        }
        guard capture.account.pending == nil else{throw LocalStoreFailure.pendingCommand}
        let savedAt=try LocalNamedManualSaves.timestamp(clock())
        return try performCore(careerID:careerID,operationID:operationID,expectedAccountRevision:expectedAccountRevision,request:.manualSave(slotName:slotName,savedAt:savedAt),authorize:authorize)
    }
    /// Metadata only; ordinary Load continues to target the latest career head and charge exactly once.
    func listNamedSaves(careerID:String,authorize:()throws->Void)throws->[LocalNamedManualSaveMetadata] {
        operationLock.lock();defer{operationLock.unlock()}
        try authorize()
        let capture=try store.captureCurrent()
        guard capture.account.careers.contains(where:{$0.careerID == careerID})else{throw LocalStoreFailure.unknownCareer}
        let result=capture.manualSlots.filter{$0.reference.careerID == careerID}.map{LocalNamedManualSaveMetadata(name:$0.name,savedAt:$0.savedAt)}
        try authorize();try store.requireCurrent(capture);return result
    }
    private func publish(_ prepared:SQLitePreparedCommit,reserve:Bool,authorize:()throws->Void)throws->LocalBackendReply {
        guard gameAttempt == nil else{throw LocalBackendFailure.unavailable}
        let original=try GameAttempt(prepared:prepared,reservationRetryEligible:reserve)
        gameAttempt=original
        return try publishOriginal(original,reserve:reserve,authorize:authorize)
    }
    private func publishOriginal(_ original:GameAttempt,reserve:Bool,authorize:()throws->Void)throws->LocalBackendReply {
        guard gameAttempt === original,!reserve || original.reservationRetryEligible else{throw LocalBackendFailure.unavailable}
        let prepared=original.prepared,command=prepared.command
        if reserve{_=try store.reservePrepared(prepared,authorize:authorize)}
        try store.stagePrepared(prepared,authorize:authorize)
        _=try store.finishBackend(command,authorize:authorize)
        let observed=try store.captureCurrent()
        return try completeOriginal(original,observed:observed,status:.completed,authorize:authorize)
    }
    private func completeOriginal(_ original:GameAttempt,observed:SQLiteStoreCapture,status:LocalBackendReply.Status,authorize:()throws->Void)throws->LocalBackendReply {
        let prepared=original.prepared,command=prepared.command
        guard gameAttempt === original,observed.account.pending == nil,
              observed.account.revision == command.reservedRevision+1,
              observed.currentReference == (try prepared.expectedReference()),observed.currentRecord == prepared.result,
              original.evidence.proves(observed),
              let proof=try store.ownedBackendOperation(careerID:command.careerID,operationID:command.candidateKey),
              proof.command == command,proof.record == prepared.result,proof.reference == (try prepared.expectedReference()) else{throw LocalBackendFailure.unavailable}
        // Final authorization/current ownership may still fail; keep the exact original until both succeed.
        let result=try reply(proof,status,authorize:authorize)
        gameAttempt=nil
        return result
    }
    /// No replacement request, rule fingerprint, source reference or orders are accepted.
    func finishPending(authorize:()throws->Void)throws->LocalBackendReply {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        return try finishPendingCore(authorize:authorize)
    }
    private func finishPendingCore(authorize:()throws->Void)throws->LocalBackendReply {
        try authorize()
        guard paidLoadAttempt == nil,!executingPaidLoad else{throw LocalBackendFailure.unavailable}
        guard deletionAttempt.value == nil else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
        let capture=try store.captureCurrent()
        if let original=gameAttempt {
            let prepared=original.prepared,command=prepared.command,source=prepared.proofSource
            let descriptor=try LocalBackendOperationCodec.descriptor(command.input)
            guard descriptor.context == context,descriptor.operationID == command.candidateKey,
                  (descriptor.request.creationArguments != nil ? command.source == nil : command.source == source.currentReference),original.evidence.proves(capture) else{throw LocalBackendFailure.unavailable}
            if let pending=capture.account.pending {
                guard pending == command else{throw LocalBackendFailure.unavailable}
                return try publishOriginal(original,reserve:false,authorize:authorize)
            }
            if capture.sameHead(as:source) {
                guard original.reservationRetryEligible,capture.sameNamespace(as:source),capture.sameNamedState(as:source),
                      capture.stagedRecord == nil,capture.currentReference == source.currentReference,capture.currentRecord == source.currentRecord,
                      capture.account.revision == source.account.revision,capture.account.balance == source.account.balance,
                      capture.account.ledger == source.account.ledger,capture.account.careers == source.account.careers,
                      capture.account.currentCareerID == source.account.currentCareerID,source.account.pending == nil else{throw LocalBackendFailure.unavailable}
                return try publishOriginal(original,reserve:true,authorize:authorize)
            }
            return try completeOriginal(original,observed:capture,status:.alreadyCompleted,authorize:authorize)
        }
        guard let command=capture.account.pending else{throw LocalBackendFailure.unavailable}
        guard LocalBackendOperationCodec.isBackend(command.input)else{throw LocalLegacyContinuation.Failure.originalRecoveryRequired}
        let descriptor=try LocalBackendOperationCodec.descriptor(command.input)
        guard descriptor.context == context,descriptor.operationID == command.candidateKey else{throw LocalBackendFailure.incompatibleContext}
        if let staged=try store.stagedBackend(capture:capture){return try publish(staged,reserve:false,authorize:authorize)}
        let source:SQLiteOwnedBackendOperation?,sourceRecord:LocalCareerRecord?
        if case .adoptLegacy=descriptor.request {source=nil;sourceRecord=try store.pendingLegacyAdoptionSource(capture:capture)}
        else {
            source=try store.pendingBackendSource(capture:capture)
            if let source{guard source.descriptor.context == context else{throw LocalBackendFailure.incompatibleContext}}
            sourceRecord=source?.record
        }
        let active=try source.map{try store.activeBackendSources($0)}
        let result=try LocalBackendComputation.compute(careerID:command.careerID,descriptor:descriptor,source:sourceRecord,current:source,match:active?.match,weekly:active?.weekly,factory:factory,catalogue:catalogue)
        let prepared=try store.preflightRecoveryBackend(capture:capture,result:result.record,outcome:result.outcome)
        return try publish(prepared,reserve:false,authorize:authorize)
    }
    /// Ordinary explicit paid Load. No account open, new proof on retry, or second owner.
    func beginPaidLoad(careerID:String,expectedAccountRevision:Int64,authorize:()throws->Void)throws->LocalBackendPaidLoadReply {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        guard !executingPaidLoad,paidLoadAttempt == nil else{throw LocalBackendFailure.unavailable}
        executingPaidLoad=true;defer{executingPaidLoad=false}
        try authorize();try requireCertain(allowExecutingLoad:true)
        let source=try store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
        guard source.account.pending == nil,source.pendingCleanup == nil else{throw LocalStoreFailure.pendingCommand}
        guard let target=source.account.careers.first(where:{$0.careerID == careerID}),source.retiredCareers[careerID] == nil else{throw LocalStoreFailure.unknownCareer}
        let prepared=try store.preflightLoad(capture:source,careerID:careerID)
        let original=PaidLoadAttempt(source:source,target:target,prepared:prepared)
        // Retain the exact opaque preparation before the first potentially charging callback/write.
        paidLoadAttempt=original
        _=try store.loadPrepared(original.prepared,authorize:authorize)
        return try completePaidLoad(original,observed:store.captureCurrent(),status:.completed,authorize:authorize)
    }
    /// Explicit Check/Continue of ONLY the native retained original. No replacement parameters.
    func finishOriginalPaidLoad(authorize:()throws->Void)throws->LocalBackendPaidLoadReply {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        guard !executingPaidLoad,let original=paidLoadAttempt,gameAttempt == nil,deletionAttempt.value == nil else{throw LocalBackendFailure.unavailable}
        executingPaidLoad=true;defer{executingPaidLoad=false}
        try authorize()
        let observed=try store.captureCurrent()
        guard observed.sameRetirementState(as:original.source)else{throw LocalBackendFailure.unavailable}
        if observed.sameHead(as:original.source) {
            // Unchanged head is NOT completed. Only this explicit original check retries the SAME prepared value.
            _=try store.loadPrepared(original.prepared,authorize:authorize)
            return try completePaidLoad(original,observed:store.captureCurrent(),status:.completed,authorize:authorize)
        }
        return try completePaidLoad(original,observed:observed,status:.alreadyCompleted,authorize:authorize)
    }
    private func completePaidLoad(_ original:PaidLoadAttempt,observed:SQLiteStoreCapture,status:LocalBackendPaidLoadReply.Status,authorize:()throws->Void)throws->LocalBackendPaidLoadReply {
        guard observed.account.revision == original.source.account.revision+1,
              observed.sameRetirementState(as:original.source),
              SQLiteUncertainAttempt.load(source:original.source,target:original.target).proves(observed),
              observed.currentReference == original.target,let record=observed.currentRecord else{throw LocalBackendFailure.unavailable}
        try authorize();try store.requireCurrent(observed)
        // Only exact completed proof and final admission clear the original, never an arbitrary successful read.
        paidLoadAttempt=nil
        return LocalBackendPaidLoadReply(status:status,capture:observed,record:record,originalExpectedAccountRevision:original.source.account.revision,completedAccountRevision:observed.account.revision)
    }
    /// Fixed deletion entrypoints share THIS owner, Store and lock with normal game operations.
    func deleteCareer(careerID:String,expectedAccountRevision:Int64,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        try authorize();try requireGameCertain()
        return try LocalCareerDeletionAuthority.delete(store:store,attempt:deletionAttempt,careerID:careerID,expectedAccountRevision:expectedAccountRevision,authorize:authorize)
    }
    func finishDeletion(authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        operationLock.lock();defer{operationLock.unlock()}
        try enterMutation();defer{executingMutation=false}
        try authorize();try requireGameCertain()
        return try LocalCareerDeletionAuthority.finishPending(store:store,attempt:deletionAttempt,authorize:authorize)
    }
    /// Diagnostic read only; it neither clears uncertainties nor starts cleanup.
    func pendingDeletion(authorize:()throws->Void)throws->LocalCareerDeletion.Receipt? {
        operationLock.lock();defer{operationLock.unlock()}
        return try LocalCareerDeletionAuthority.pendingCleanup(store:store,authorize:authorize)
    }
    func readMatchSummary(careerID:String,operationID:String,authorize:()throws->Void)throws->LocalJSONValue {
        operationLock.lock();defer{operationLock.unlock()}
        try authorize()
        guard let proof=try store.ownedBackendOperation(careerID:careerID,operationID:operationID)else{throw LocalBackendFailure.unavailable}
        let result=try LocalOwnedMatchSummary.project(proof)
        try authorize();try store.requireOwnedBackendCurrent(proof);return result
    }
}
