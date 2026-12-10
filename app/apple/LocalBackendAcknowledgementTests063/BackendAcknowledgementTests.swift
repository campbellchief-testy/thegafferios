import Foundation

/// Source-authored native units; read-only053 data providers only, never a private proof constructor.
@main enum BackendAcknowledgementTests063 {
    typealias T=Storage053
    typealias V=LocalJSONValue
    static var cases:[String]=[]
    static func test(_ name:String,_ body:()throws->Void)throws {print("CASE \(name)");try body();cases.append(name)}
    static func traced<A>(_ label:String,_ body:()throws->A)throws->A {
        print("STEP "+label)
        do {let value=try body();print("DONE "+label);return value}
        catch {print("FAILED "+label+": "+String(describing:error));throw error}
    }
    static func invalid(_ e:Error)->Bool {guard let v=e as? LocalBackendFailure else{return false};if case .invalidEvidence=v{return true};if case .invalidRequest=v{return true};return false}
    static func request(_ h:T.Harness,_ action:LocalBackendRequest)throws->LocalBackendReply {try h.perform(action)}
    static func equalPayload(_ before:LocalCareerRecord,_ after:LocalCareerRecord)throws {
        try T.check(before.careerID==after.careerID && before.name==after.name,"same career/name")
        try T.check(before.world==after.world,"whole world unchanged including clocks, cash, queues, RNG and reports")
        for pair in [(before.selection,after.selection),(before.report,after.report),(before.compact,after.compact),(before.weekly,after.weekly)] {
            try T.check(LocalStoreCodec.bytes(pair.0 ?? .null,maximumBytes:LocalSQLiteGameStore.blobLimit)==LocalStoreCodec.bytes(pair.1 ?? .null,maximumBytes:LocalSQLiteGameStore.blobLimit),"exact retained payload bytes")
        }
    }
    static func codec()throws {
        let match=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:4),weekly=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:6)
        try test("strict two-mode request and outcome cardinality") {
            let normal=try LocalBackendOperationCodec.request(.acknowledgePresentation(.weekly(sourceMatch:match,sourceWeekly:weekly)))
            try T.check(normal == .object(["family":.string("presentation-acknowledgement"),"mode":.string("weekly"),"source_match":.string(match),"source_weekly":.string(weekly)]),"closed weekly shape")
            try T.check(LocalBackendOperationCodec.request(LocalBackendOperationCodec.request(normal))==normal,"weekly exact codec roundtrip")
            let final=try LocalBackendOperationCodec.request(.acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:match)))
            try T.check(final.object?.count==3 && final["source_weekly"]==nil,"final omits weekly key entirely")
            var invalids:[V]=[]
            for mode in ["unknown","", "Weekly"]{var d=normal.object!;d["mode"] = .string(mode);invalids.append(.object(d))}
            var null=normal.object!;null["source_weekly"] = .null;invalids.append(.object(null))
            var missing=normal.object!;missing.removeValue(forKey:"source_weekly");invalids.append(.object(missing))
            var extra=final.object!;extra["source_weekly"] = .string(weekly);invalids.append(.object(extra))
            var numeric=normal.object!;numeric["source_match"] = .bool(true);invalids.append(.object(numeric))
            var callerPhase=normal.object!;callerPhase["continuation"] = .string("office");invalids.append(.object(callerPhase))
            for value in invalids {try T.reject("closed ACK parser rejects malformed cardinality/type"){_=try LocalBackendOperationCodec.request(value)}}
        }
    }
    /// Duplicated genuine INPUT state only: no extra generation/grant or live import/adoption claim.
    final class Branch {
        let root:URL,claims:T.Claims,fault:T.Fault,assets:T.Assets
        var store:LocalSQLiteGameStore,authority:LocalBackendAuthority
        init(copying source:T.Harness)throws {
            // Every Store call above/below returns and closes SQL handles; original remains immutable while copied.
            let original=try source.store.captureCurrent(),claim=try source.claims.exported(),url=source.store.databaseURL
            guard !FileManager.default.fileExists(atPath:url.path+"-wal"),!FileManager.default.fileExists(atPath:url.path+"-journal") else{throw T.Failure.assertion("source fixture still has a SQL sidecar")}
            let bytes=try Data(contentsOf:url),temporary=try T.temporary()
            let copiedClaims=T.Claims();copiedClaims.replaceFixtureData(claim);let copiedFault=T.Fault()
            // Store construction only binds the fixed namespace; no account/DB initialization is called.
            let copiedStore=try LocalSQLiteGameStore(root:temporary,accountKey:T.account,claims:copiedClaims,protection:.temporaryTestPOSIX,fault:copiedFault.call)
            let copy=copiedStore.databaseURL
            try FileManager.default.createDirectory(at:copy.deletingLastPathComponent(),withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            try bytes.write(to:copy,options:.atomic);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:copy.path)
            try T.check(Data(contentsOf:copy)==bytes && Data(contentsOf:url)==bytes && source.claims.exported()==claim,"exact immutable DB/claim INPUT copy")
            let capture=try copiedStore.captureCurrent()
            try T.check(capture.account.revision==original.account.revision && capture.account.ledger==original.account.ledger && capture.account.balance==original.account.balance && capture.currentReference==original.currentReference,"copied baseline no regrant/debit/ref change")
            root=temporary;claims=copiedClaims;fault=copiedFault;store=copiedStore;assets=source.assets;authority=try source.assets.bootstrap.makeAuthority(store:copiedStore)
            _=try copiedStore.activeBackendSources(copiedStore.currentBackend(capture:capture)!) // Fresh opaque proofs decoded by THIS Store.
        }
        func close(){T.remove(root)}
        func perform(_ action:LocalBackendRequest)throws->LocalBackendReply {
            let rev=try store.library().revision
            return try authority.perform(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:rev+1),expectedAccountRevision:rev,request:action,authorize:{})
        }
        func reopen()throws {store=try LocalSQLiteGameStore(root:root,accountKey:T.account,claims:claims,protection:.temporaryTestPOSIX,fault:fault.call);authority=try assets.bootstrap.makeAuthority(store:store)}
        func unchanged(_ label:String,_ body:()throws->Void)throws {
            let before=try T.evidence(store:store,claimData:claims.exported())
            try T.reject(label,accept:{($0 as? LocalStoreFailure) == .corrupt || BackendAcknowledgementTests063.invalid($0) || BackendAcknowledgementTests063.unavailable($0)},body)
            try T.check(T.evidence(store:store,claimData:claims.exported())==before,label+" no publication/economic change")
        }
    }
    static func unavailable(_ e:Error)->Bool {guard let v=e as? LocalBackendFailure else{return false};if case .unavailable=v{return true};return false}
    static func wrapperAndRecovery(_ original:T.Harness,matchID:String,weeklyID:String,diagnostic:Bool=false)throws {
        let action=LocalBackendPresentationAcknowledgement.weekly(sourceMatch:matchID,sourceWeekly:weeklyID)
        for manual in [false,true] {
            let b=try traced("fork fresh Store baseline"){try Branch(copying:original)};defer{b.close()}
            let start=try b.store.captureCurrent(),weekly=start.currentRecord!
            if manual {
                let rev=start.account.revision
                _=try b.authority.saveNamed(careerID:T.career,operationID:LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:rev+1),expectedAccountRevision:rev,slotName:"063 weekly wrapper",authorize:{})
            }else{_=try traced("fork ordinary save wrapper"){try b.perform(.save)}}
            let acknowledged=try traced("fork ACK after wrapper"){try b.perform(.acknowledgePresentation(action))}
            if diagnostic{print("DIAGNOSTIC first save-wrapper ACK boundary reached; later cases NOT run");return}
            try test(manual ? "manual-wrapper weekly ACK allowed without laundering financial authority":"save-wrapper weekly ACK allowed without laundering financial authority") {
                try equalPayload(weekly,acknowledged.record)
                let offers=try LocalContinuationRules.offerKeys(acknowledged.record.world)
                try T.check(!offers.isEmpty,"genuine copied unreviewed queue")
                try b.unchanged("wrapper ACK cannot authorize financial KeepOpen"){_=try b.perform(.keepOffersOpen(keys:offers))}
            }
        }
        let recovery=try Branch(copying:original);defer{recovery.close()}
        let before=try recovery.store.captureCurrent();recovery.fault.point = .afterCandidateCommit
        try T.reject("original ACK candidate interruption"){_=try recovery.perform(.acknowledgePresentation(action))}
        let pending=try recovery.store.captureCurrent().account.pending!
        try T.check(LocalBackendOperationCodec.request(LocalBackendOperationCodec.descriptor(pending.input).request)==LocalBackendOperationCodec.request(.acknowledgePresentation(action)),"original exact mode and source IDs retained")
        try recovery.reopen();let result=try recovery.authority.finishPending(authorize:{})
        try test("original pending ACK recovers after Store restart without replacement intent") {
            try T.check(result.reference.blobKey==pending.candidateKey,"same immutable candidate key")
            try equalPayload(before.currentRecord!,result.record)
            try T.check(recovery.store.library().ledger==before.account.ledger && recovery.store.library().balance==before.account.balance,"recovery never settles or charges")
        }
    }
    static func normal(_ assets:T.Assets,diagnostic:Bool=false)throws {
        let h=try T.Harness(assets);defer{h.close()};let created=try h.create()
        let falseMatch=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:created.observedAccountRevision+1)
        try h.unchanged("premature ACK before match",accept:invalid){_=try request(h,.acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:falseMatch)))}
        print("INPUT actual normal match kernel; no captured expected result")
        let matched=try request(h,.match(fixtureIndex:-4,selection:assets.selection(created.record.world),mode:.instant)),matchID=matched.reference.blobKey
        try T.check(matched.record.continuation == .matchPresentation && matched.outcome.value["season_advanced"] == .bool(false),"genuine ordinary match precondition")
        try h.unchanged("ordinary match cannot use final ACK",accept:invalid){_=try request(h,.acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:matchID)))}
        let weekly=try request(h,.weekly(sourceMatch:matchID)),weeklyID=weekly.reference.blobKey
        try T.check(weekly.record.continuation == .weeklyPresentation && weekly.record.weekly != nil,"actual weekly presentation")
        let source=try h.store.captureCurrent(),proof=try h.store.currentBackend(capture:source)!,active=try h.store.activeBackendSources(proof)
        guard let originalMatch=active.match,let originalWeekly=active.weekly else{throw T.Failure.assertion("actual owned interval sources")}
        let action=LocalBackendPresentationAcknowledgement.weekly(sourceMatch:matchID,sourceWeekly:weeklyID)
        try test("prospective altered ACK record and outcome fail Store source validation") {
            let operation=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:source.account.revision+1)
            let descriptor=try LocalBackendComputation.descriptor(operationID:operation,request:.acknowledgePresentation(action),context:assets.bootstrap.context,source:proof.record)
            let computed=try traced("positive ACK compute"){try LocalBackendComputation.compute(careerID:T.career,descriptor:descriptor,source:proof.record,current:proof,match:originalMatch,weekly:originalWeekly,factory:assets.bootstrap.factory,catalogue:assets.bootstrap.catalogue)}
            _=try traced("positive ACK prospective preflight"){try h.store.preflightBackend(capture:source,descriptor:descriptor,result:computed.record,outcome:computed.outcome)}
            print("STEP mutated record negative")
            var root=computed.record.world.state.object!,calendar=root["calendar"]!.object!;calendar["tick"] = .integer(calendar["tick"]!.integer!+1);root["calendar"] = .object(calendar)
            let altered=try LocalCareerRecord(careerID:computed.record.careerID,name:computed.record.name,world:LocalWorldState(state:.object(root)),selection:computed.record.selection,report:computed.record.report,compact:computed.record.compact,weekly:computed.record.weekly,continuation:computed.record.continuation)
            try T.reject("changed world cannot be acknowledged",accept:{($0 as? LocalStoreFailure) == .corrupt || invalid($0)}){_=try h.store.preflightBackend(capture:source,descriptor:descriptor,result:altered,outcome:computed.outcome)}
            print("DONE mutated record negative");print("STEP mutated outcome negative")
            var outcome=computed.outcome.value.object!,detail=outcome["detail"]!.object!;detail["continuation"] = .string(computed.record.continuation == .office ? "requiredChoices":"office");outcome["detail"] = .object(detail)
            try T.reject("altered outcome phase cannot be acknowledged",accept:{($0 as? LocalStoreFailure) == .corrupt || invalid($0)}){_=try h.store.preflightBackend(capture:source,descriptor:descriptor,result:computed.record,outcome:LocalBackendOutcome(.object(outcome)))}
            print("DONE mutated outcome negative")
            try T.check(h.store.captureCurrent().sameHead(as:source),"prospective checks do not publish")
        }
        print("STEP swapped source IDs")
        try h.unchanged("swapped original IDs",accept:invalid){_=try request(h,.acknowledgePresentation(.weekly(sourceMatch:weeklyID,sourceWeekly:matchID)))}
        print("DONE swapped source IDs");print("STEP foreign source ID")
        let foreign=try LocalBackendOperationCodec.operationKey(careerID:T.second,reservedRevision:6)
        try h.unchanged("foreign weekly source",accept:invalid){_=try request(h,.acknowledgePresentation(.weekly(sourceMatch:matchID,sourceWeekly:foreign)))}
        print("DONE foreign source ID");print("STEP stale source ID")
        try h.unchanged("stale unrelated source",accept:invalid){_=try request(h,.acknowledgePresentation(.weekly(sourceMatch:created.reference.blobKey,sourceWeekly:weeklyID)))}
        print("DONE stale source ID")
        try wrapperAndRecovery(h,matchID:matchID,weeklyID:weeklyID,diagnostic:diagnostic)
        if diagnostic{return}
        let before=try h.store.captureCurrent(),account=before.account,requires=try LocalContinuationRules.requiresChoices(weekly.record.world)
        let acknowledged=try request(h,.acknowledgePresentation(action))
        try test("actual weekly ACK changes only phase and ordinary publication revision") {
            try equalPayload(weekly.record,acknowledged.record)
            try T.check(acknowledged.record.continuation == (requires ? .requiredChoices:.office),"actual queues choose phase")
            let after=try h.store.captureCurrent()
            try T.check(after.account.revision==account.revision+2 && after.account.balance==account.balance && after.account.ledger==account.ledger,"reserve+publication but no account credit/debit")
            try T.check(acknowledged.outcome.value["active_match"]==matched.reference.json && acknowledged.outcome.value["active_weekly"]==weekly.reference.json,"exact original refs, no self marker")
            let parsed=try LocalBackendOutcome(acknowledged.outcome.value);var wrong=parsed.value.object!;wrong["active_weekly"] = .null
            try T.reject("weekly ACK outcome needs weekly ref"){_=try LocalBackendOutcome(.object(wrong))}
            for field in ["mode","acknowledgement_version","extra"] {
                var d=parsed.value.object!,detail=d["detail"]!.object!
                if field == "mode"{detail[field] = .string("season-advanced-match")}else if field == "acknowledgement_version"{detail[field] = .bool(true)}else{detail[field] = .bool(true)}
                d["detail"] = .object(detail)
                try T.reject("ACK outcome exact detail/mode/version"){_=try LocalBackendOutcome(.object(d))}
            }
            var selfMarker=parsed.value.object!;selfMarker["active_match"] = .string("self")
            try T.reject("ACK cannot create match self marker"){_=try LocalBackendOutcome(.object(selfMarker))}
        }
        let stable=try h.evidence()
        _=try h.authority.perform(careerID:T.career,operationID:acknowledged.reference.blobKey,expectedAccountRevision:acknowledged.originalExpectedAccountRevision,request:.acknowledgePresentation(action),authorize:{})
        try T.check(h.evidence()==stable,"same original intent retry does not publish twice")
        try h.unchanged("same operation key changed mode conflicts",accept:T.conflict){_=try h.authority.perform(careerID:T.career,operationID:acknowledged.reference.blobKey,expectedAccountRevision:acknowledged.originalExpectedAccountRevision,request:.acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:matchID)),authorize:{})}
        try h.unchanged("duplicate fresh ACK",accept:invalid){_=try request(h,.acknowledgePresentation(action))}
        let offers=try LocalContinuationRules.offerKeys(acknowledged.record.world)
        try T.check(!offers.isEmpty,"actual unreviewed offer queue makes financial positive nonvacuous")
        let savedAfterACK=try Branch(copying:h);defer{savedAfterACK.close()};_=try savedAfterACK.perform(.save)
        try savedAfterACK.unchanged("generic save after ACK does not preserve financial authority"){_=try savedAfterACK.perform(.keepOffersOpen(keys:offers))}
        let reviewed=try request(h,.keepOffersOpen(keys:offers))
        try test("immediate owned weekly ACK permits flag-only financial KeepOpen") {
            try T.check(reviewed.outcome.value["family"] == .string("offer-review"),"actual financial review route")
            try T.check(reviewed.record.world==LocalOfferReview.keepOpen(world:acknowledged.record.world,offerKeys:offers),"only actual review flags changed")
            try T.check(h.store.library().ledger==account.ledger && h.store.library().balance==account.balance,"review adds no account economics")
        }
    }
    /// Explicit full-factory derived final INPUT, adapted from056 fixtures, never expected match/world output.
    static func finalInput(_ assets:T.Assets)throws->(LocalCareerRecord,Int) {
        var world=try assets.bootstrap.factory.create(baseSeed:90210,humanClubName:"Liverpool",country:"England")
        var living=LocalLivingCareer(world:world,catalogue:assets.bootstrap.catalogue);try living.ensure();world=try living.snapshot()
        world=try LocalEconomyCommands.apply(state:LocalEconomyCommandState(world:world,rejectedOfferOrder:LocalBackendSnapshotAdapter.order(world.state["economy"]?["rejected_offers"])),command:.removeShortlistPlayer(key:"absent063-input")).world
        var root=world.state.object!,fixtures=root["fixtures"]!.array!,tables=root["tables"]!.array!
        let human=root["human_club_key"]!,index=fixtures.count
        fixtures=fixtures.map{value in var f=value.object!;f["home_goals"] = .integer(0);f["away_goals"] = .integer(0);f["winner_club_key"] = f["knockout"] == .bool(true) ? f["home_club_key"]!:.null;return .object(f)}
        fixtures.append(.object(["competition":.string("European Cup"),"round":.integer(4),"date":.string("2027-03-13"),"home_club_key":human,"away_club_key":.integer(64),"home_goals":.null,"away_goals":.null,"winner_club_key":.null,"knockout":.bool(true),"is_final":.bool(true)]))
        for i in tables.indices {var row=tables[i].object!;for field in ["won","lost","goals_for","goals_against"]{row[field] = .integer(0)};row["played"] = .integer(30);row["drawn"] = .integer(30);row["points"] = .integer(30);row["rank"] = .integer(Int64(i%16+1));tables[i] = .object(row)}
        root["fixtures"] = .array(fixtures);root["tables"] = .array(tables)
        var cups=root["cups"]!.object!;for (name,key) in [("FA Cup",0),("League Cup",16)]{var c=cups[name]!.object!;c["winner"] = .integer(Int64(key));c["fixture_indexes"] = .array([]);cups[name] = .object(c)};root["cups"] = .object(cups)
        var competitions=root["european_competitions"]!.object!
        for (name,key) in [("European Cup",64),("Cup Winners' Cup",65),("UEFA Cup",66)]{var c=competitions[name]!.object!;c["winner"] = .integer(Int64(key));c["fixture_indexes"] = .array([]);competitions[name] = .object(c)}
        var european=competitions["European Cup"]!.object!;european["winner"] = .null;european["stage"] = .string("final");european["round"] = .integer(4);european["fixture_indexes"] = .array([.integer(Int64(index))]);european["ties"] = .array([]);competitions["European Cup"] = .object(european);root["european_competitions"] = .object(competitions)
        var calendar=root["calendar"]!.object!;calendar["stage"] = .string("league");calendar["tick"] = .integer(49);calendar["week"] = .integer(30);root["calendar"] = .object(calendar)
        var economy=root["economy"]!.object!;economy["market_tick"] = .integer(7);root["economy"] = .object(economy)
        root["match_reports"] = .array([]);root["season_statistics"] = .object(["clubs":.array([]),"players":.array([])])
        var career=root["living"]!.object!,board=career["board"]!.object!;board["appointment_matches_played"] = .integer(0);board["appointment_grace_matches"] = .integer(20);career["board"] = .object(board);root["living"] = .object(career)
        return try (LocalCareerRecord(careerID:T.career,name:"Derived063 final INPUT",world:LocalWorldState(state:.object(root))),index)
    }
    static func finalComputation(_ assets:T.Assets)throws {
        let (input,index)=try finalInput(assets)
        try T.check(input.world.state["fixtures"]!.array!.filter{$0["home_goals"] == .null}.count==1,"sole unplayed real final INPUT")
        let matchID=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:10000)
        let request=LocalBackendRequest.match(fixtureIndex:index,selection:try assets.selection(input.world),mode:.instant)
        let descriptor=try LocalBackendComputation.descriptor(operationID:matchID,request:request,context:assets.bootstrap.context,source:input)
        print("INPUT real032 European final includes finance/completion/playoffs/annual/rollover; no opaque Store-owned-final claim")
        let computed=try LocalBackendComputation.compute(careerID:T.career,descriptor:descriptor,source:input,current:nil,match:nil,weekly:nil,factory:assets.bootstrap.factory,catalogue:assets.bootstrap.catalogue)
        // Syntax-only plain projections for the pure helper. NOT SQLiteOwnedBackendOperation constructors/receipts.
        let prior=try LocalCareerReference(record:input,revision:9998,blobHash:GameDataBundle.hash(T.bytes(input)))
        let command=try LocalPendingCommand(accountKey:T.account,careerID:T.career,action:.saveCareer,input:LocalBackendOperationCodec.descriptor(descriptor),source:prior,reservedRevision:10000)
        let reference=try LocalCareerReference(record:computed.record,revision:10000,blobHash:GameDataBundle.hash(T.bytes(computed.record)))
        let projection:LocalBackendComputation.PresentationSource=(computed.record,reference,descriptor,computed.outcome,command,T.account,"derived-final-unit-namespace")
        let action=LocalBackendPresentationAcknowledgement.seasonAdvancedMatch(sourceMatch:matchID)
        let acknowledged=try LocalBackendComputation.acknowledgePresentation(source:projection,action:action,match:projection,weekly:nil)
        try test("genuine032 already-financed final plain-helper ACK retains result without another finance") {
            try T.check(computed.outcome.value["season_advanced"] == .bool(true) && computed.record.report?["season_finance"]?.object != nil && computed.record.world.state["calendar"]?["season"] == .integer(2),"actual final route, not fabricated flags")
            try T.check(computed.record.world.state["economy"]?["market_tick"] == .integer(8),"real032 final financed exactly once from declared tick7")
            try T.check(computed.record.weekly==nil && computed.record.compact != nil && computed.record.world.state["match_reports"] == .array([]),"final independent compact survives cleared world reports")
            try equalPayload(computed.record,acknowledged.record)
            try T.check(acknowledged.outcome.value["active_match"]==reference.json && acknowledged.outcome.value["active_weekly"] == .null && acknowledged.outcome.value["source_weekly"] == .null,"retain final match and no weekly invention")
            let requires=try LocalContinuationRules.requiresChoices(computed.record.world)
            try T.check(acknowledged.record.continuation == (requires ? .requiredChoices:.office),"actual final queues determine phase")
            let interval:LocalBackendProgressionAdmission.Interval=(computed.record,computed.outcome,reference,request)
            if requires {try T.reject("038 retains final required queues",accept:{($0 as? LocalBackendProgressionAdmission.Failure) == .requiredDecisionsPending}){try LocalBackendProgressionAdmission.require(request:.completeSeason,currentRecord:acknowledged.record,activeMatch:interval,activeWeekly:nil)}}
            else{try LocalBackendProgressionAdmission.require(request:.completeSeason,currentRecord:acknowledged.record,activeMatch:interval,activeWeekly:nil)}
            try T.reject("final cannot use weekly ACK with missing weekly",accept:invalid){_=try LocalBackendComputation.acknowledgePresentation(source:projection,action:.weekly(sourceMatch:matchID,sourceWeekly:matchID),match:projection,weekly:nil)}
        }
        var wrongCompact=computed.record.compact!.object!;wrongCompact["home_goals"] = .integer(wrongCompact["home_goals"]!.integer!+1)
        let altered=try LocalCareerRecord(careerID:T.career,name:computed.record.name,world:computed.record.world,selection:computed.record.selection,report:computed.record.report,compact:.object(wrongCompact),weekly:nil,continuation:.matchPresentation)
        var changed=projection;changed.record=altered
        try T.reject("altered final compact rejected by helper",accept:invalid){_=try LocalBackendComputation.acknowledgePresentation(source:changed,action:action,match:projection,weekly:nil)}
        let ackID=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:10002),ackDescriptor=try LocalBackendComputation.descriptor(operationID:ackID,request:.acknowledgePresentation(action),context:assets.bootstrap.context,source:computed.record)
        let ackCommand=try LocalPendingCommand(accountKey:T.account,careerID:T.career,action:.saveCareer,input:LocalBackendOperationCodec.descriptor(ackDescriptor),source:reference,reservedRevision:10002)
        let ackReference=try LocalCareerReference(record:acknowledged.record,revision:10002,blobHash:GameDataBundle.hash(T.bytes(acknowledged.record)))
        let finalACK:LocalBackendComputation.PresentationSource=(acknowledged.record,ackReference,ackDescriptor,acknowledged.outcome,ackCommand,T.account,"derived-final-unit-namespace")
        try T.reject("final mode cannot claim weekly financial acknowledgement",accept:unavailable){try LocalBackendComputation.requireFinancialAcknowledgement(finalACK,match:projection,weekly:projection)}
    }
    static func main()throws {
        setbuf(stdout,nil);guard CommandLine.arguments.count==2 else{throw T.Failure.assertion("usage: acknowledgement-tests repo")}
        let assets=try T.Assets(repo:URL(fileURLWithPath:CommandLine.arguments[1]))
        if ProcessInfo.processInfo.environment["GAFFER_ACK063_DIAGNOSE_NORMAL"] == "1" {
            try normal(assets,diagnostic:true)
            print("DIAGNOSTIC completed only affected normal window; no full-suite acceptance")
            return
        }
        try codec();try normal(assets);try finalComputation(assets)
        print("PASS acknowledgement063 cases=\(cases.count) assertions=\(T.assertions) noPHP/no-live-profile")
    }
}
