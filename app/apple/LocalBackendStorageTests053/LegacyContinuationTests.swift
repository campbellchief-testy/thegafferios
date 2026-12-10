import Foundation

enum LegacyContinuationTests053 {
    typealias T=Storage053
    static func run(_ assets:T.Assets)throws {
        let legacy=try T.legacy(assets,postMatch:true,deriveExpiry:true);defer{legacy.dispose()}
        let source=try legacy.file.captureCurrent(),sourceRef=source.currentReference!,sourceBytes=try T.bytes(legacy.record),archive=try T.archiveDigest(legacy.root)
        let receipt=try LocalCopiedSQLiteImporter.importCopy(root:legacy.root,readyClaimData:legacy.claims.exported()),store=try receipt.makeStore(),authority=try assets.bootstrap.makeAuthority(store:store)
        let original=try store.captureCurrent(),op=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:original.account.revision+1)
        var forged=sourceRef.json.object!;forged["blob_hash"] = .string(String(repeating:"d",count:64))
        let beforeBadRef=try T.evidence(store:store,claimData:receipt.exportedClaimData())
        try T.reject("reference syntax is not current ownership",accept:T.conflict){_=try authority.adoptLegacy(careerID:T.career,operationID:op,expectedAccountRevision:original.account.revision,sourceReference:LocalCareerReference(json:.object(forged)),authorize:{})}
        try T.check(T.evidence(store:store,claimData:receipt.exportedClaimData())==beforeBadRef,"wrong adoption expectation no mutation")
        let adopted=try authority.adoptLegacy(careerID:T.career,operationID:op,expectedAccountRevision:original.account.revision,sourceReference:sourceRef,authorize:{})
        try T.check(T.bytes(adopted.record)==sourceBytes && adopted.outcome.value["family"] == .string("legacy-adoption"),"exact-record new descendant, not historical restamp")
        try T.check(adopted.outcome.value["active_match"] == .null && adopted.outcome.value["active_weekly"] == .null,"no fabricated owned match/weekly binding")
        try T.check(store.library().balance==original.account.balance && store.library().ledger==original.account.ledger && store.captureCurrent().manualSlots==original.manualSlots,"adoption zero account economics/slots")
        let unchanged=try T.evidence(store:store,claimData:receipt.exportedClaimData())
        _=try authority.adoptLegacy(careerID:T.career,operationID:op,expectedAccountRevision:original.account.revision,sourceReference:sourceRef,authorize:{})
        try T.check(T.evidence(store:store,claimData:receipt.exportedClaimData())==unchanged,"original adoption replay no new descendant")
        try T.reject("schema1 row never a V2 owned operation"){_=try store.ownedBackendOperation(careerID:T.career,operationID:sourceRef.blobKey)}
        try T.reject("adoption not fake simulation summary"){_=try authority.readMatchSummary(careerID:T.career,operationID:op,authorize:{})}
        func bridge(_ action:LocalLegacyContinuationAction)throws->LocalBackendReply {
            let revision=try store.library().revision
            return try authority.continueLegacy(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,action:action,authorize:{})
        }
        func blocked(_ request:LocalBackendRequest)throws {
            let before=try T.evidence(store:store,claimData:receipt.exportedClaimData()),revision=try store.library().revision
            try T.reject("unfinished bridge cannot be hidden by ordinary mutation",accept:T.unfinished){_=try authority.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,request:request,authorize:{})}
            try T.check(T.evidence(store:store,claimData:receipt.exportedClaimData())==before,"unfinished guard no head/claim/blob change")
        }
        try blocked(.save);try blocked(.manualSave(slotName:"Must not hide",savedAt:"2026-12-10T00:00:00.000Z"))
        let settled=try bridge(.settleWeekly)
        try T.check(settled.record.continuation == .weeklyPresentation && settled.record.weekly != nil,"actual new weekly kernel from preserved unfinanced result")
        let beforeDuplicate=try T.evidence(store:store,claimData:receipt.exportedClaimData())
        try T.reject("duplicate settlement before reserve"){_=try bridge(.settleWeekly)}
        try T.check(T.evidence(store:store,claimData:receipt.exportedClaimData())==beforeDuplicate,"duplicate financing no effect")
        _=try bridge(.acknowledgeWeekly)
        let expired=legacy.derivedExpiredKey!,quote=try LocalContractDecisions.quote(world:store.resumeCurrent().world,playerKey:expired)
        try T.check((quote["minimum_weekly_wage_minor_units"]?.integer ?? 0)>1,"derived eligible senior, meaningful underoffer")
        let failed=try bridge(.resolve(.renew(playerKey:expired,weeklyWage:1,years:1,signingFee:0)))
        try T.check(failed.outcome.value["detail"]?["effect"]?["contract_outcome"]?["status"] == .string("rejected"),"rejected renewal is committed successful outcome")
        let attempt=failed.record.world.state["players"]!.array!.first{$0["player_key"] == .integer(Int64(expired))}!["contract"]!["renewal_attempts"]!
        let failedEvidence=try T.evidence(store:store,claimData:receipt.exportedClaimData())
        _=try authority.continueLegacy(careerID:T.career,operationID:failed.reference.blobKey,expectedAccountRevision:failed.originalExpectedAccountRevision,action:.resolve(.renew(playerKey:expired,weeklyWage:1,years:1,signingFee:0)),authorize:{})
        try T.check(T.evidence(store:store,claimData:receipt.exportedClaimData())==failedEvidence && attempt == .integer(1),"rejected attempt exactly once on retry")
        let demand=try LocalContractDecisions.quote(world:store.resumeCurrent().world,playerKey:expired)
        _=try bridge(.resolve(.renew(playerKey:expired,weeklyWage:Int(demand["minimum_weekly_wage_minor_units"]!.integer!),years:1,signingFee:Int(demand["minimum_signing_fee_minor_units"]!.integer!))))
        let trials=try store.resumeCurrent().world.state["living"]!["youth"]!["trialists"]!.array!.filter{$0["review_pending"] == .bool(true)}
        try T.check(!trials.isEmpty,"actual pending academy decisions, not vacuous growth/control")
        for (i,t) in trials.enumerated() {
            let key=t["trialist_key"]!.string!
            let action:LocalPendingClubDecision=i==0 ? .signTrialist(key:key):(t["trial_matches_remaining"]!.integer!>0 ? .retainTrialist(key:key):.releaseTrialist(key:key))
            _=try bridge(.resolve(action))
        }
        let offers=try LocalContinuationRules.offerKeys(store.resumeCurrent().world)
        try T.check(!offers.isEmpty,"actual unreviewed batch for bridge review")
        let office=try bridge(.keepOffersOpen(offers))
        try T.check(office.record.continuation == .office,"actual queues discharged to office")
        let revision=try store.library().revision
        let saved=try authority.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,request:.save,authorize:{})
        try T.check(saved.outcome.value["family"] == .string("save"),"office releases to normal V2 save (else regression)")
        try T.check(T.archiveDigest(legacy.root)==archive,"all original legacy head/blob archive bytes retained")
        let reopened=try LocalCopiedSQLiteImporter.reopenCopy(root:legacy.root,latestReadyClaimData:receipt.exportedClaimData()).makeStore()
        try T.check(T.bytes(reopened.resumeCurrent())==T.bytes(saved.record) && reopened.library().balance==500,"copied-origin data reopen preserves continued record and account balance")
        try pending(assets,record:legacy.record)
    }
    static func pending(_ assets:T.Assets,record:LocalCareerRecord)throws {
        for point in [SQLiteStoreFaultPoint.afterHeadCommit,.afterCandidateCommit] {
            let h=try T.Harness(assets);defer{h.close()}
            let old=try h.store.reserve(action:.createCareer,careerID:T.career,expectedRevision:h.store.library().revision,input:.object(["test_fixture":.string("actual generated V1 record")]))
            try h.store.stage(old,record:record);_=try h.store.finish(old)
            let source=try h.store.captureCurrent().currentReference!,revision=try h.store.library().revision
            h.fault.point=point
            try T.reject("interrupted original adoption \(point)"){_=try h.authority.adoptLegacy(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),expectedAccountRevision:revision,sourceReference:source,authorize:{})}
            let original=try h.store.captureCurrent().account.pending!
            try h.reopen();let completed=try h.authority.finishPending(authorize:{})
            try T.check(completed.reference.blobKey==original.candidateKey && T.bytes(completed.record)==T.bytes(record),"staged/unstaged original adoption recovery exact")
            if point == .afterHeadCommit {
                let legacy=try T.Harness(assets);defer{legacy.close()}
                let create=try legacy.store.reserve(action:.createCareer,careerID:T.career,expectedRevision:legacy.store.library().revision,input:.object(["test_fixture":.string("V1 original command")]))
                try legacy.store.stage(create,record:record);_=try legacy.store.finish(create)
                let ref=try legacy.store.captureCurrent().currentReference!
                let reserved=try legacy.store.reserve(action:.saveCareer,careerID:T.career,expectedRevision:legacy.store.library().revision,input:.object(["old_original":.string("must not reinterpret")]))
                let before=try legacy.evidence()
                try T.reject("old durable pending needs original recovery",accept:T.originalRecovery){_=try legacy.authority.adoptLegacy(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:reserved.reservedRevision+1),expectedAccountRevision:reserved.reservedRevision,sourceReference:ref,authorize:{})}
                try T.reject("finishPending cannot replay old V1 intent",accept:T.originalRecovery){_=try legacy.authority.finishPending(authorize:{})}
                try T.check(legacy.evidence()==before && legacy.store.library().pending==reserved,"old pending remains exact and uncleared")
            }
        }
    }
}
