import Foundation
import Darwin

enum NamedDeletionTests053 {
    typealias T=Storage053
    static func run(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create()
        let head=try h.store.captureCurrent();try T.check(head.headSchemaVersion==1 && head.manualSlots.isEmpty,"schema1 before first named finish")
        let first=try h.named("One"),firstMeta=try h.store.captureCurrent()
        try T.check(firstMeta.headSchemaVersion==2 && firstMeta.manualSlots.count==1 && firstMeta.manualSlots[0].reference==first.reference,"first named finish upgrades exact head")
        let createdAt=firstMeta.manualSlots[0].createdAt
        for name in ["Two","Three","Four","Five"]{_=try h.named(name)}
        try h.unchanged("sixth account-wide name denied",accept:T.conflict){_=try h.named("Six")}
        let rewrite=try h.named("One"),rewritten=try h.store.captureCurrent()
        try T.check(rewritten.manualSlots.map(\.name)==["One","Two","Three","Four","Five"] && rewritten.manualSlots[0].createdAt==createdAt && rewritten.manualSlots[0].reference==rewrite.reference,"overwrite preserves slot order/createdAt")
        try h.unchanged("old overwritten operation never restores original name",accept:T.conflict){_=try h.authority.saveNamed(careerID:T.career,operationID:first.reference.blobKey,expectedAccountRevision:first.originalExpectedAccountRevision,slotName:"One",authorize:{})}
        _=try h.perform(.save)
        let beforeRetry=try h.evidence(),retry=try h.authority.saveNamed(careerID:T.career,operationID:rewrite.reference.blobKey,expectedAccountRevision:rewrite.originalExpectedAccountRevision,slotName:"One",authorize:{})
        try T.check(retry.reference==rewrite.reference && h.evidence()==beforeRetry,"still-current named root authenticates older result without a write")
        let second=try h.create(id:T.second,name:"Second career",club:"Arsenal")
        try h.unchanged("five limit shared across careers"){_=try h.named("Six",id:T.second)}
        _=try h.named("One",id:T.second)
        try T.check(h.authority.listNamedSaves(careerID:T.career,authorize:{}).count==4 && h.authority.listNamedSaves(careerID:T.second,authorize:{}).count==1,"existing account name reassigns career")
        let slots=try h.store.captureCurrent().manualSlots
        _=try h.store.loadCareer(T.career,expectedRevision:h.store.library().revision)
        try T.check(h.store.library().balance==499 && h.store.captureCurrent().manualSlots==slots,"paid Load preserves all named entries")
        let revision=try h.store.library().revision
        h.fault.point = .afterHeadCommit
        try T.reject("logical deletion committed before witness"){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:revision,authorize:{})}
        let logical=try h.store.captureCurrent() // explicit repair/read before the no-new-effect admission comparison
        try T.check(logical.pendingCleanup==T.career && logical.retiredCareers[T.career]?.cleanupPending==true,"original logical removal retained for explicit finish")
        try h.unchanged("game cannot bypass outstanding deletion"){_=try h.perform(.save,id:T.second)}
        let result=try h.authority.finishDeletion(authorize:{})
        let after=try h.store.captureCurrent()
        try T.check(!result.receipt.cleanupPending && after.account.careers.count==1 && after.account.careers[0].careerID==second.reference.careerID && after.account.balance==499,"actual completed deletion preserves other career/credits")
        try T.check(after.manualSlots.count==1 && after.manualSlots[0].reference.careerID==T.second,"deleted career named roots removed, unrelated name retained")
        let evidence=try h.evidence(),again=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:revision,authorize:{})
        try T.check(again.alreadyCompleted && h.evidence()==evidence,"deletion retry original receipt, no additional purge/debit")
        try h.unchanged("retired career ID cannot resurrect"){_=try h.create(id:T.career)}
        let canonical="\u{00e9}",decomposed="e\u{0301}"
        let unicode=try T.Harness(assets);defer{unicode.close()};_=try unicode.create();_=try unicode.named(canonical);_=try unicode.named(decomposed)
        let names=try unicode.store.captureCurrent().manualSlots.map(\.name)
        try T.check(names.count==2 && names[0].utf8.elementsEqual(canonical.utf8) && names[1].utf8.elementsEqual(decomposed.utf8),"UTF8-distinct canonically equivalent names remain separate")
        try timestampRecovery(assets)
    }
    final class Clock {var calls=0;func now()->Date {calls+=1;return Date(timeIntervalSince1970:1_700_000_000+Double(calls))}}
    static func timestampRecovery(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create();let clock=Clock()
        h.authority=LocalBackendAuthority(store:h.store,catalogue:assets.bootstrap.catalogue,factory:assets.bootstrap.factory,context:assets.bootstrap.context,clock:clock.now)
        h.fault.point = .afterCandidateCommit
        try T.reject("named candidate interrupted"){_=try h.named("Original timestamp")}
        let pending=try h.store.captureCurrent()
        guard let command=pending.account.pending,case let .manualSave(name,savedAt)=try LocalBackendOperationCodec.descriptor(command.input).request else{throw T.Failure.assertion("actual pending manual descriptor")}
        try T.check(clock.calls==1 && pending.headSchemaVersion==1 && pending.manualSlots.isEmpty,"first named reservation retains schema1 and one captured clock")
        let complete=try h.authority.finishPending(authorize:{})
        try T.check(clock.calls==1 && h.store.captureCurrent().manualSlots[0].savedAt==savedAt,"named recovery uses original savedAt, no recapture")
        let before=try h.evidence()
        _=try h.authority.saveNamed(careerID:T.career,operationID:complete.reference.blobKey,expectedAccountRevision:complete.originalExpectedAccountRevision,slotName:name,authorize:{})
        try T.check(clock.calls==1 && h.evidence()==before,"named original retry no fresh clock or head")
    }
    static func wallet(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create()
        for i in 1...500 {
            let snapshot=try h.store.library();_=try h.store.loadCareer(T.career,expectedRevision:snapshot.revision)
            if i%50==0{print("wallet committed \(i)/500");fflush(stdout)}
        }
        let empty=try h.store.library()
        try T.check(empty.balance==0 && empty.ledger.count==501,"500 actual paid Load debits plus one grant")
        try T.check(empty.ledger.dropFirst().allSatisfy{$0["delta"] == .integer(-1)},"all actual debit rows exactly minus one")
        try h.unchanged("501st Load denied",accept:{($0 as? LocalStoreFailure) == .insufficientCredits}){_=try h.store.loadCareer(T.career,expectedRevision:empty.revision)}
        let evidence=try h.evidence();_=try h.store.resumeCurrent();_=try h.store.library();try h.reopen()
        try T.check(h.evidence()==evidence && h.store.library().balance==0,"resume/restart never regrant or recharge")
    }
}
