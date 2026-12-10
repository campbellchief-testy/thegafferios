import Foundation

/// Disposable native original-attempt checks; no match kernel, SQL fixture or replacement proof.
enum GameReentryTests053 {
    typealias T=Storage053
    static func unavailable(_ error:Error)->Bool {(error as? LocalBackendFailure) == .unavailable}
    static func injected(_ error:Error)->Bool {if case T.Failure.injected=error{return true};return false}
    static func key(_ revision:Int64)throws->String {try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1)}
    static func save(_ h:T.Harness,authorize:()throws->Void)throws->LocalBackendReply {
        let revision=try h.store.library().revision
        return try h.authority.perform(careerID:T.career,operationID:key(revision),expectedAccountRevision:revision,request:.save,authorize:authorize)
    }
    static func assertEconomic(_ h:T.Harness,_ source:SQLiteStoreCapture)throws {
        let now=try h.store.library()
        try T.check(now.balance==source.account.balance && now.ledger==source.account.ledger,"original game completion has no account economics")
    }
    static func deniedReserve(_ h:T.Harness)throws->SQLiteStoreCapture {
        let before=try h.store.captureCurrent(),evidence=try h.evidence();var calls=0
        try T.reject("revoke actual reserve callback",accept:injected) {
            _=try save(h,authorize:{calls+=1;if calls==2{throw T.Failure.injected}})
        }
        try T.check(calls==2 && h.authority.hasUnresolvedGameOperation,"same native original retained before reserve")
        let after=try h.store.captureCurrent()
        try T.check(after.sameHead(as:before) && after.account.pending==nil && after.stagedRecord==nil && h.evidence()==evidence,"revoked reserve writes nothing")
        return before
    }
    static func run(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()}
        print("GAME066 create original survives pre-reserve denial")
        let genesis=try h.store.captureCurrent(),originalKey=try key(genesis.account.revision);var calls=0
        try T.reject("create reserve authorization revoked",accept:injected) {
            _=try h.authority.createNamed(careerID:T.career,operationID:originalKey,expectedAccountRevision:genesis.account.revision,seed:18241,careerName:"066 original label",clubName:"Liverpool",country:"England",authorize:{calls+=1;if calls==2{throw T.Failure.injected}})
        }
        try T.check(calls==2 && h.authority.hasUnresolvedGameOperation && h.authority.hasUnresolvedFrontendOperation,"create carries real unreserved debt")
        try T.check(h.store.captureCurrent().sameHead(as:genesis) && h.store.library().careers.isEmpty,"no ghost pending/create on denial")
        try T.reject("denied explicit Finish keeps create",accept:injected){_=try h.authority.finishPending(authorize:{throw T.Failure.injected})}
        try T.check(h.authority.hasUnresolvedGameOperation,"denied Finish did not release original")
        let created=try h.authority.finishPending(authorize:{})
        try T.check(created.reference.blobKey==originalKey && created.originalExpectedAccountRevision==genesis.account.revision && created.observedAccountRevision==genesis.account.revision+2,"create completes original key and revisions")
        try T.check(created.record.careerID==T.career && created.record.name=="066 original label" && created.reference.clubName=="Liverpool" && created.record.world.state["base_seed"] == .integer(18241),"create preserves original labels and seed")
        try T.check(h.store.library().careers.count==1 && !h.authority.hasUnresolvedGameOperation,"one create, original released only on reply")
        try assertEconomic(h,genesis)

        print("GAME066 unchanged original save survives reads and blocked replacement commands")
        let before=try deniedReserve(h),originalBytes=try T.bytes(before.currentRecord!),saveKey=try key(before.account.revision)
        _=try h.store.library();_=try h.store.captureCurrent();_=try h.store.resumeCurrent()
        _=try h.authority.listNamedSaves(careerID:T.career,authorize:{})
        _=try h.authority.pendingDeletion(authorize:{})
        try T.check(h.authority.hasUnresolvedFrontendOperation && !h.authority.hasUnresolvedPaidLoad,"free reads preserve game debt")
        try h.unchanged("new request cannot abandon unreserved original",accept:unavailable){_=try h.perform(.save)}
        try h.unchanged("new named save cannot abandon original",accept:unavailable){_=try h.named("replacement")}
        try h.unchanged("paid load cannot abandon original",accept:unavailable){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
        try h.unchanged("delete cannot abandon original",accept:unavailable){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
        var retryCalls=0
        try h.unchanged("explicit retry reserve denied again",accept:injected){_=try h.authority.finishPending(authorize:{retryCalls+=1;if retryCalls==2{throw T.Failure.injected}})}
        try T.check(retryCalls==2 && h.authority.hasUnresolvedGameOperation,"same original remains retryable")
        let saved=try h.authority.finishPending(authorize:{})
        try T.check(saved.reference.blobKey==saveKey && saved.observedAccountRevision==before.account.revision+2 && T.bytes(saved.record)==originalBytes,"same original save bytes and exactly one publication")
        try assertEconomic(h,before)
        try T.check(!h.authority.hasUnresolvedFrontendOperation,"authorized current reply clears original")

        print("GAME066 completed but final reply revoked retains original")
        let replySource=try h.store.captureCurrent(),replyKey=try key(replySource.account.revision);calls=0
        try T.reject("revoke final reply",accept:injected){_=try save(h,authorize:{calls+=1;if calls==5{throw T.Failure.injected}})}
        let published=try h.store.captureCurrent()
        try T.check(calls==5 && published.account.pending==nil && published.account.revision==replySource.account.revision+2 && h.authority.hasUnresolvedGameOperation,"committed receipt still requires authorized reply")
        try T.reject("read cannot release completed debt",accept:injected){_=try h.authority.readMatchSummary(careerID:T.career,operationID:replyKey,authorize:{throw T.Failure.injected})}
        _=try h.store.resumeCurrent();try T.check(h.authority.hasUnresolvedGameOperation,"resume cannot clear lost reply")
        let completed=try h.authority.finishPending(authorize:{})
        try T.check(completed.status == .alreadyCompleted && completed.reference.blobKey==replyKey && h.store.captureCurrent().sameHead(as:published),"explicit completed check adds no head transition")
        try assertEconomic(h,replySource)

        print("GAME066 retained pending and staged; cold pending and staged recovery")
        for cold in [false,true] {
            for point in [SQLiteStoreFaultPoint.afterHeadCommit,.afterCandidateCommit] {
                let source=try h.store.captureCurrent(),expected=try T.bytes(source.currentRecord!)
                h.fault.point=point
                try T.reject("actual reserve/stage interruption",accept:injected){_=try h.perform(.save)}
                let pending=try h.store.captureCurrent(),command=pending.account.pending!
                try T.check((pending.stagedRecord != nil) == (point == .afterCandidateCommit),"actual pending/staged fault boundary")
                if cold{try h.reopen();try T.check(!h.authority.hasUnresolvedGameOperation,"new owner does not guess lost in-memory original")}
                let result=try h.authority.finishPending(authorize:{})
                try T.check(result.reference.blobKey==command.candidateKey && T.bytes(result.record)==expected,"retained/cold recovery uses exact original command/result")
                try T.check(h.store.library().pending==nil && !h.authority.hasUnresolvedGameOperation,"completed original released")
                try assertEconomic(h,source)
            }
        }

        print("GAME066 saveNamed legitimate nesting captures clock once")
        var clockCalls=0
        h.authority=LocalBackendAuthority(store:h.store,catalogue:assets.bootstrap.catalogue,factory:assets.bootstrap.factory,context:assets.bootstrap.context,clock:{clockCalls+=1;return Date(timeIntervalSince1970:1700000000)})
        let namedSource=try h.store.library(),namedKey=try key(namedSource.revision)
        let named=try h.authority.saveNamed(careerID:T.career,operationID:namedKey,expectedAccountRevision:namedSource.revision,slotName:"066 slot",authorize:{})
        let namedRetry=try h.authority.saveNamed(careerID:T.career,operationID:namedKey,expectedAccountRevision:namedSource.revision,slotName:"066 slot",authorize:{})
        try T.check(clockCalls==1 && namedRetry.reference==named.reference && namedRetry.status == .alreadyCompleted,"private delegation preserves one captured timestamp")
        let reservedSource=try h.store.library();h.fault.point = .afterCandidateCommit
        try T.reject("named candidate interrupted",accept:injected){_=try h.authority.saveNamed(careerID:T.career,operationID:key(reservedSource.revision),expectedAccountRevision:reservedSource.revision,slotName:"066 pending slot",authorize:{})}
        // An explicit Finish, not new saveNamed arguments, resolves this owner-retained request.
        _=try h.authority.finishPending(authorize:{})
        try T.check(clockCalls==2 && !h.authority.hasUnresolvedGameOperation,"named original finishes without a second clock capture")

        try competing(h)
        try reentry(h)
    }
    static func reentry(_ h:T.Harness)throws {
        print("GAME066 authorize mutation reentry rejected before effects")
        let source=try h.store.captureCurrent(),operation=try key(source.account.revision);var checked=false
        let checkNested:()throws->Void={
            if checked{return};checked=true
            try T.reject("nested perform",accept:unavailable){_=try h.authority.perform(careerID:T.career,operationID:operation,expectedAccountRevision:source.account.revision,request:.save,authorize:{})}
            try T.reject("nested finish game",accept:unavailable){_=try h.authority.finishPending(authorize:{})}
            try T.reject("nested named save",accept:unavailable){_=try h.authority.saveNamed(careerID:T.career,operationID:operation,expectedAccountRevision:source.account.revision,slotName:"nested",authorize:{})}
            try T.reject("nested load",accept:unavailable){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:source.account.revision,authorize:{})}
            try T.reject("nested finish load",accept:unavailable){_=try h.authority.finishOriginalPaidLoad(authorize:{})}
            try T.reject("nested delete",accept:unavailable){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:source.account.revision,authorize:{})}
            try T.reject("nested finish deletion",accept:unavailable){_=try h.authority.finishDeletion(authorize:{})}
            try T.check(h.store.captureCurrent().sameHead(as:source),"all nested calls rejected before state change")
        }
        _=try h.authority.perform(careerID:T.career,operationID:operation,expectedAccountRevision:source.account.revision,request:.save,authorize:checkNested)
        try T.check(checked && !h.authority.hasUnresolvedFrontendOperation,"outer completes with no stale flags")
        let loadSource=try h.store.captureCurrent();var calls=0
        try T.reject("retain actual uncharged load",accept:injected){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:loadSource.account.revision,authorize:{calls+=1;if calls==2{throw T.Failure.injected}})}
        try h.unchanged("game blocked by retained paid load",accept:unavailable){_=try h.perform(.save)}
        try h.unchanged("game Finish blocked by retained load",accept:unavailable){_=try h.authority.finishPending(authorize:{})}
        let loaded=try h.authority.finishOriginalPaidLoad(authorize:{})
        try T.check(loaded.capture.account.balance==loadSource.account.balance-1 && !h.authority.hasUnresolvedFrontendOperation,"original load proof and single charge unchanged")
        h.fault.point = .afterHeadCommit
        try T.reject("retain actual original deletion",accept:injected){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:h.store.library().revision,authorize:{})}
        try T.check(h.authority.hasUnresolvedFrontendOperation,"deletion retained by same owner")
        try T.reject("game blocked by deletion",accept:{($0 as? LocalCareerDeletion.Failure) == .unresolvedAttempt}){_=try h.perform(.save)}
        try T.reject("game Finish blocked by deletion",accept:{($0 as? LocalCareerDeletion.Failure) == .unresolvedAttempt}){_=try h.authority.finishPending(authorize:{})}
        _=try h.authority.finishDeletion(authorize:{})
        try T.check(!h.authority.hasUnresolvedFrontendOperation,"deletion finishes through same authority")
    }
    static func competing(_ h:T.Harness)throws {
        print("GAME066 competing head/different pending fail closed")
        // Keep the sole genuinely created career; the second owner only changes its actual head.
        let before=try h.store.captureCurrent(),id=before.currentRecord!.careerID,operation=try LocalBackendOperationCodec.operationKey(careerID:id,reservedRevision:before.account.revision+1)
        var calls=0
        try T.reject("retain original before external change",accept:injected){_=try h.authority.perform(careerID:id,operationID:operation,expectedAccountRevision:before.account.revision,request:.save,authorize:{calls+=1;if calls==2{throw T.Failure.injected}})}
        let other=try h.assets.bootstrap.makeAuthority(store:h.store)
        _=try other.beginPaidLoad(careerID:id,expectedAccountRevision:before.account.revision,authorize:{})
        let changed=try h.evidence()
        try T.reject("unrelated changed head is not completion",accept:unavailable){_=try h.authority.finishPending(authorize:{})}
        try T.check(h.evidence()==changed && h.authority.hasUnresolvedGameOperation,"conflict retains original without overwriting current")
        // New native owner has no original to invent; existing legitimate current source remains usable.
        h.authority=other
        let source=try h.store.captureCurrent(),next=try LocalBackendOperationCodec.operationKey(careerID:id,reservedRevision:source.account.revision+1);calls=0
        try T.reject("retain original for pending conflict",accept:injected){_=try h.authority.perform(careerID:id,operationID:next,expectedAccountRevision:source.account.revision,request:.save,authorize:{calls+=1;if calls==2{throw T.Failure.injected}})}
        let competitor=try h.assets.bootstrap.makeAuthority(store:h.store);h.fault.point = .afterHeadCommit
        try T.reject("different actual pending intent",accept:injected){_=try competitor.saveNamed(careerID:id,operationID:next,expectedAccountRevision:source.account.revision,slotName:"066 competing",authorize:{})}
        // The injected durable head may still need its ordinary witness repair. Establish a
        // coherent pending baseline before asserting that rejecting another intent writes nothing.
        let coherentPending=try h.store.captureCurrent()
        guard let pending=coherentPending.account.pending,case .manualSave=try LocalBackendOperationCodec.descriptor(pending.input).request else{throw T.Failure.assertion("coherent competing pending fixture")}
        try T.check(h.authority.hasUnresolvedGameOperation,"coherent witness repair preserves the original native attempt")
        let pendingEvidence=try h.evidence()
        try T.reject("different pending cannot replace native original",accept:unavailable){_=try h.authority.finishPending(authorize:{})}
        try T.check(h.authority.hasUnresolvedGameOperation && h.evidence()==pendingEvidence,"original pending conflict has no writes")
        let wrong=LocalBackendAuthority(store:h.store,catalogue:h.assets.bootstrap.catalogue,factory:h.assets.bootstrap.factory,context:try LocalBackendRuleContext(fingerprint:String(repeating:"b",count:64)))
        try T.reject("cold pending incompatible context",accept:{($0 as? LocalBackendFailure) == .incompatibleContext}){_=try wrong.finishPending(authorize:{})}
        _=try competitor.finishPending(authorize:{})
        h.authority=competitor
    }
}
