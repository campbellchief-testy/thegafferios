import Foundation
import Dispatch

enum AuthorityStoreTests053 {
    typealias T=Storage053
    static func run(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()}
        let genesis=try h.store.library()
        try T.check(genesis.balance==500 && genesis.ledger.count==1 && genesis.revision==1,"one native grant")
        let created=try h.create(),original=try T.bytes(created.record)
        try T.check(created.record.name=="Separate career label" && created.reference.clubName=="Liverpool","041 display/club labels independent")
        let createdRevision=created.observedAccountRevision
        let retry=try h.authority.createNamed(careerID:T.career,operationID:created.reference.blobKey,expectedAccountRevision:created.originalExpectedAccountRevision,seed:18241,careerName:"Separate career label",clubName:"Liverpool",country:"England",authorize:{})
        try T.check(retry.reference==created.reference && h.store.library().revision==createdRevision,"create retry no new ID/grant/head")
        try h.unchanged("changed create label",accept:T.conflict){_=try h.authority.createNamed(careerID:T.career,operationID:created.reference.blobKey,expectedAccountRevision:created.originalExpectedAccountRevision,seed:18241,careerName:"Different",clubName:"Liverpool",country:"England",authorize:{})}
        let oldShape=try LocalBackendOperationCodec.request(.create(seed:7,name:"My Club",country:"England"))
        try T.check(Set(oldShape.object!.keys)==["family","seed","name","country"],"old create four-field shape retained")
        var mixed=oldShape.object!;mixed["career_name"] = .string("mixed")
        try T.reject("mixed creation keysets"){_=try LocalBackendOperationCodec.request(.object(mixed))}
        let saved=try h.perform(.save) // Regression: source/create else must not bind the bridge-family guard.
        try T.check(T.bytes(saved.record)==original && saved.reference.revision>created.reference.revision,"ordinary V2 save remains supported")
        try T.check(h.store.library().balance==500 && h.store.library().ledger==genesis.ledger,"save zero account economics")
        try h.unchanged("stale save revision",accept:T.stale){_=try h.authority.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:createdRevision+2),expectedAccountRevision:createdRevision+1,request:.save,authorize:{})}
        try h.unchanged("wrong current career cannot be implicitly selected"){let revision=try h.store.library().revision;_=try h.authority.perform(careerID:T.second,operationID:LocalBackendOperationCodec.operationKey(careerID:T.second,reservedRevision:revision+1),expectedAccountRevision:revision,request:.save,authorize:{})}
        try h.unchanged("native admission denial"){let revision=try h.store.library().revision;_=try h.authority.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,request:.save,authorize:{throw T.Failure.injected})}
        let wrong=LocalBackendAuthority(store:h.store,catalogue:assets.bootstrap.catalogue,factory:assets.bootstrap.factory,context:try LocalBackendRuleContext(fingerprint:String(repeating:"b",count:64)))
        try h.unchanged("incompatible rule descriptor cannot relabel current result"){let revision=try h.store.library().revision;_=try wrong.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,request:.save,authorize:{})}
        try freshBytesAfterWarmReturn(assets)
        try concurrency(h)
        try recovery(h)
        try actualInterval(h)
    }
    static func freshBytesAfterWarmReturn(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()}
        _=try h.create()
        let named=try h.named("Warm referenced slot")
        _=try h.perform(.save) // slot is now a historical immutable root, not an alias for current.
        let warm=try h.store.captureCurrent()
        try T.check(warm.manualSlots.count==1 && warm.manualSlots[0].reference==named.reference && warm.currentReference != named.reference,"real current and historical slot rows to warm")
        _=try h.store.currentBackend(capture:warm)
        let account=try h.store.library(),claim=try h.claims.exported()
        try T.check(account.balance==500 && account.ledger.count==1 && account.pending==nil,"warm-return input has one grant and no pending/debit")
        // All Store/connection calls above have returned. Tamper only our disposable SQL row, then reuse SAME instance.
        try T.corruptReferencedCandidateAfterWarmReturn(h,reference:named.reference)
        let corrupt:(Error)->Bool={($0 as? LocalStoreFailure) == .corrupt}
        try h.unchanged("fresh library rejects post-warm slot bytes",accept:corrupt){_=try h.store.library()}
        try h.unchanged("fresh capture rejects post-warm slot bytes",accept:corrupt){_=try h.store.captureCurrent()}
        try h.unchanged("fresh resume rejects post-warm slot bytes",accept:corrupt){_=try h.store.resumeCurrent()}
        try T.check(h.claims.exported()==claim,"tampered read cannot replace claim or silently grant again")
    }
    final class Replies {
        private let lock=NSLock()
        private(set) var values:[LocalBackendReply]=[]
        private(set) var failures:[Error]=[]
        func put(_ body:()throws->LocalBackendReply){let result=Result{try body()};lock.lock();defer{lock.unlock()};switch result{case .success(let value):values.append(value);case .failure(let error):failures.append(error)}}
    }
    static func concurrency(_ h:T.Harness)throws {
        let before=try h.store.library(),key=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:before.revision+1),replies=Replies(),group=DispatchGroup()
        for _ in 0..<2 {
            group.enter();DispatchQueue.global().async {
                defer{group.leave()}
                replies.put{try h.authority.perform(careerID:T.career,operationID:key,expectedAccountRevision:before.revision,request:.save,authorize:{})}
            }
        }
        group.wait()
        try T.check(replies.failures.isEmpty && replies.values.count==2,"same-owner duplicate calls both resolve")
        try T.check(replies.values[0].reference==replies.values[1].reference && h.store.library().revision==before.revision+2,"same operation has one result/two revisions")
        try T.check(h.store.library().ledger==before.ledger,"same-owner duplicate has no account effects")
    }
    static func recovery(_ h:T.Harness)throws {
        let source=try h.store.resumeCurrent(),ledger=try h.store.library().ledger
        h.fault.point = .afterCandidateCommit
        try T.reject("staged candidate interruption"){_=try h.perform(.save)}
        let pending=try h.store.captureCurrent()
        try T.check(pending.account.pending != nil && pending.stagedRecord != nil,"actual original staged pending retained")
        let originalInput=pending.account.pending!.input,key=pending.account.pending!.candidateKey
        try T.reject("pending candidate not completed ownership",accept:{($0 as? LocalStoreFailure) == .pendingCommand}){_=try h.store.ownedBackendOperation(careerID:T.career,operationID:key)}
        let finished=try h.authority.finishPending(authorize:{})
        try T.check(finished.reference.blobKey==key && T.bytes(finished.record)==T.bytes(source),"same staged result and locator finished")
        try T.check(try LocalBackendOperationCodec.descriptor(originalInput).operationID==key,"original descriptor survives interruption")
        try T.check(h.store.library().ledger==ledger && h.store.library().pending==nil,"recovery no new debit/grant")
        h.fault.point = .afterHeadCommit;h.fault.skip=1 // reserve first, completion second
        try T.reject("completion committed before witness"){_=try h.perform(.save)}
        let recovered=try h.authority.finishPending(authorize:{})
        try T.check(T.bytes(recovered.record)==T.bytes(source) && h.store.library().ledger==ledger,"committed completion reconciles without reroll")
        try h.reopen();let revision=try h.store.library().revision
        try T.check(T.bytes(h.store.resumeCurrent())==T.bytes(source),"same-source reopened record")
        _=try h.store.library();try T.check(h.store.library().revision==revision,"healthy repeated reads free")
    }
    static func actualInterval(_ h:T.Harness)throws {
        let source=try h.store.resumeCurrent(),selection=try h.assets.selection(source.world)
        let match=try h.perform(.match(fixtureIndex:-4,selection:selection,mode:.full))
        try T.check(match.outcome.value["family"] == .string("match") && match.record.weekly==nil,"actual new-engine match outcome")
        let summary=try h.authority.readMatchSummary(careerID:T.career,operationID:match.reference.blobKey,authorize:{})
        try T.check(summary.object != nil,"actual owned summary exists")
        try h.unchanged("038 blocks next match while weekly unpaid",accept:{($0 as? LocalBackendProgressionAdmission.Failure) == .priorCycleUnsettled}){_=try h.perform(.match(fixtureIndex:-3,selection:selection,mode:.full))}
        let weekly=try h.perform(.weekly(sourceMatch:match.reference.blobKey))
        try T.check(weekly.record.weekly != nil && weekly.record.continuation == .weeklyPresentation,"actual one weekly kernel")
        try h.unchanged("duplicate weekly cannot finance twice"){_=try h.perform(.weekly(sourceMatch:match.reference.blobKey))}
        let bytes=try T.bytes(weekly.record),head=try h.store.library()
        try h.reopen();try T.check(T.bytes(h.store.resumeCurrent())==bytes && h.store.library().revision==head.revision && h.store.library().ledger==head.ledger,"weekly report/current/ledger coherent after reopen")
    }
}
