import Foundation
import Darwin

protocol Frontend076Harness:AnyObject {
    var root:URL{get}
    var store:LocalSQLiteGameStore{get}
    var authority:LocalBackendAuthority{get}
    var assets:Storage053.Assets{get}
    func reopen()throws
    func evidence()throws->String
}
extension Storage053.Harness:Frontend076Harness{}

@main enum BackendFullSeasonTraversalTests076 {
    typealias T=Storage053;typealias V=LocalJSONValue
    static let binding="native076-independent",origin=LocalOrigin(nativeAccountEpoch:"qa076-account",viewEpoch:"qa076-document")
    static var mutations=0,matches=0,weeklies=0,acknowledgements=0,preseason=0,choices=0,employment=0,reopens=0
    static var watched=false,sawSeasonReview=false,finalAcknowledged=false
    static func check(_ value:@autoclosure()throws->Bool,_ label:String)throws{try T.check(try value(),label)}
    static func request(_ action:String,_ fields:[String:V]=[:])throws->LocalBackendFrontendRequest{var d=fields;d["version"] = .integer(2);d["binding"] = .string(binding);d["action"] = .string(action);d["expectedNativeAccountEpoch"] = .string(origin.nativeAccountEpoch);d["expectedViewEpoch"] = .string(origin.viewEpoch);return try LocalBackendFrontendRequest(data:V.object(d).encoded(),binding:binding)}
    static func args(_ h:any Frontend076Harness)throws->[String:V]{["careerID":.string(T.career),"expectedAccountRevision":.integer(try h.store.library().revision)]}
    static func controller(_ h:any Frontend076Harness)throws->LocalBackendFrontendController{try LocalBackendFrontendController(store:h.store,authority:h.authority,bundle:GameDataBundle(fileURL:h.assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json")),catalogue:h.assets.bootstrap.catalogue,ruleContext:h.assets.bootstrap.context,origin:origin,authorize:{_ in})}
    static func value(_ reply:LocalBackendFrontendReply,_ stage:String)throws->V{if !reply.isSuccess{let bytes=try reply.wire.encoded(maximumBytes:64*1024);print("FAIL076 stage=\(stage) envelope=\(String(decoding:bytes,as:UTF8.self))")};try check(reply.isSuccess,"\(stage) success");return reply.wire["value"]!}
    static func capabilities(_ snapshot:V)throws->Set<String>{guard let rows=snapshot["capabilities"]?.object else{throw T.Failure.assertion("capabilities object")};return Set(rows.compactMap{$0.value == .bool(true) ? $0.key:nil})}
    static func world(_ h:any Frontend076Harness)throws->LocalWorldState{guard let record=try h.store.captureCurrent().currentRecord else{throw T.Failure.assertion("current record")};return record.world}
    static func seasonStage(_ h:any Frontend076Harness)throws->(Int,String,String){let capture=try h.store.captureCurrent();guard let record=capture.currentRecord,let season=record.world.state["calendar"]?["season"]?.integer,let stage=record.world.state["calendar"]?["stage"]?.string else{throw T.Failure.assertion("season stage")};return(Int(season),stage,record.continuation.rawValue)}
    struct Invariants {let balance:Int64,ledger:[V],careerIDs:[String],archives:[String]}
    static func archiveNames(_ h:any Frontend076Harness)throws->[String]{let directory=h.root.appendingPathComponent(T.account,isDirectory:true);guard FileManager.default.fileExists(atPath:directory.path)else{return []};return try FileManager.default.contentsOfDirectory(atPath:directory.path).filter{$0.hasPrefix("career-") && $0.hasSuffix(".json")}.sorted()}
    static func invariants(_ h:any Frontend076Harness)throws->Invariants{let account=try h.store.captureCurrent().account;return Invariants(balance:account.balance,ledger:account.ledger,careerIDs:account.careers.map(\.careerID).sorted(),archives:try archiveNames(h))}
    static func coherent(_ h:any Frontend076Harness,_ initial:Invariants)throws{let account=try h.store.captureCurrent().account;try check(account.balance==initial.balance && account.ledger==initial.ledger,"wallet balance and ledger coherent");try check(account.careers.map(\.careerID).sorted()==initial.careerIDs,"career identities coherent");try check(try archiveNames(h)==initial.archives,"career archives coherent")}
    static func resume(_ c:LocalBackendFrontendController,_ h:any Frontend076Harness)async throws->V{let revision=try h.store.library().revision,reply=await c.execute(try request("resumeLocalCareer"),origin:origin),snapshot=try value(reply,"resumeLocalCareer");try check(!reply.committed && snapshot["accountRevision"] == .integer(revision),"resume exact revision and read only");return snapshot}
    static func mutate(_ cap:String,_ action:String,_ fields:[String:V],snapshot:V,c:LocalBackendFrontendController,h:any Frontend076Harness)async throws->V{let advertised=try capabilities(snapshot);try check(advertised.contains(cap),"\(action) advertised on exact revision");let before=try h.store.captureCurrent(),beforeRevision=before.account.revision;var all=try args(h);for(k,v)in fields{all[k]=v};let state=try seasonStage(h);print("STEP076 #\(mutations+1) action=\(action) revision=\(beforeRevision) season=\(state.0) stage=\(state.1) continuation=\(state.2)");fflush(stdout);let reply=await c.execute(try request(action,all),origin:origin),next=try value(reply,action),after=try h.store.captureCurrent();try check(reply.committed && after.account.revision==beforeRevision+2,"\(action) one publication");try check(next["accountRevision"] == .integer(after.account.revision),"\(action) exact returned revision");mutations+=1;return next}
    static func nextFixture(_ h:any Frontend076Harness)throws->(Int,Bool){let w=try world(h),human=Int(w.state["human_club_key"]!.integer!),name=w.state["clubs"]!.array![human]["name"]!.string!,rows=try LocalCalendarViews.fixtures(w)["fixtures"]!.array!;let candidates=rows.filter{$0["playable"] == .bool(true) && $0["home_goals"] == .null && ($0["home_club"] == .string(name) || $0["away_club"] == .string(name) || $0["watchable_final"] == .bool(true))}.sorted{let a=$0["date"]?.string ?? "",b=$1["date"]?.string ?? "";return a==b ? ($0["fixture_index"]?.integer ?? 0)<($1["fixture_index"]?.integer ?? 0):a.utf8.lexicographicallyPrecedes(b.utf8)};guard let f=candidates.first,let raw=f["fixture_index"]?.integer else{throw T.Failure.assertion("advertised match has fixture")};return(Int(raw),f["home_club"] == .string(name) || f["away_club"] == .string(name))}
    static func neutral(_ source:V)throws->V{guard var d=source.object else{throw T.Failure.assertion("advice selection")};d["starting"] = .array([]);d["bench"] = .array([]);d["individual_tactics"] = .object([:]);d["planned_substitutions"] = .array([]);return .object(d)}
    static func targetFixtureAdviceContract(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create(name:"QA076 advice contract",club:"Liverpool",seed:18241);let c=try controller(h),snapshot=try await resume(c,h),before=try h.evidence(),revision=try h.store.library().revision
        guard let formation=snapshot["selection"]?["formation"]?.string ?? snapshot["football"]?["club"]?["default_formation"]?.string else{throw T.Failure.assertion("advice formation")}
        var adviceFields=try args(h);adviceFields["formation"] = .string(formation);let reply=await c.execute(try request("localTeamAdvice",adviceFields),origin:origin);_=try value(reply,"selection-contract advice")
        try check(!reply.committed && (try h.evidence())==before && (try h.store.library().revision)==revision,"team advice remains same-revision and write free")
        var stored=try assets.bootstrap.factory.create(baseSeed:18241,humanClubName:"Liverpool",country:"England")
        guard let humanRaw=stored.state["human_club_key"]?.integer,let human=Int(exactly:humanRaw),let fixtures=stored.state["fixtures"]?.array else{throw T.Failure.assertion("selection contract world")}
        let stale=try LocalSeasonSelection.selection(world:&stored,clubKey:human)
        guard let staleStarting=stale["starting"]?.array?.compactMap(\.integer).map(Int.init),let staleBench=stale["bench"]?.array?.compactMap(\.integer).map(Int.init),let formation=stale["formation"]?.string else{throw T.Failure.assertion("stale advice selection")}
        for(index,fixture)in fixtures.enumerated() where [fixture["home_club_key"]?.integer,fixture["away_club_key"]?.integer].contains(humanRaw) && LocalLineupValidator.isInternationalWindow(fixture.object ?? [:]) {
            var root=stored.state.object!;root["active_fixture_index"] = .integer(Int64(index));var target=try LocalWorldState(state:.object(root));let callups=try LocalLineupValidator.calledUpPlayers(world:target)
            guard !Set(staleStarting+staleBench).isDisjoint(with:callups)else{continue}
            do{try LocalLineupValidator.validate(world:target,clubKey:human,starting:staleStarting,bench:staleBench,formation:formation);throw T.Failure.assertion("stale advice unexpectedly executable")}
            catch LocalLineupValidator.Failure.internationalDuty{}
            let fresh=try LocalSeasonSelection.selection(world:&target,clubKey:human)
            guard let starting=fresh["starting"]?.array?.compactMap(\.integer).map(Int.init),let bench=fresh["bench"]?.array?.compactMap(\.integer).map(Int.init),let freshFormation=fresh["formation"]?.string else{throw T.Failure.assertion("target advice selection")}
            try LocalLineupValidator.validate(world:target,clubKey:human,starting:starting,bench:bench,formation:freshFormation)
            try check(Set(starting+bench).isDisjoint(with:callups),"target-fixture advice excludes international duty")
            print("PASS076-SELECTION fixture=\(index) callups=\(callups.sorted()) staleSelected=\(Set(staleStarting+staleBench).intersection(callups).sorted())")
            return
        }
        throw T.Failure.assertion("deterministic international-window selection drift")
    }
    static func dismissedWeeklyContract(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create(name:"QA076 dismissed weekly",club:"Liverpool",seed:18241)
        let created=try h.store.captureCurrent(),selection=try assets.selection(created.currentRecord!.world),match=try h.perform(.match(fixtureIndex:-4,selection:selection,mode:.instant))
        guard var root=match.record.world.state.object,var living=root["living"]?.object,var manager=living["manager"]?.object else{throw T.Failure.assertion("dismissed fixture living state")}
        manager["status"] = .string("unemployed");living["manager"] = .object(manager);root["living"] = .object(living)
        let dismissed=try LocalContinuationRules.replacing(match.record,world:LocalWorldState(state:.object(root)),continuation:.matchPresentation)
        let revision=try h.store.library().revision,key=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:revision+1),descriptor=try LocalBackendComputation.descriptor(operationID:key,request:.save,context:assets.bootstrap.context,source:match.record)
        let outcome=try LocalBackendOutcome(.object(["family":.string("save"),"fixture_index":.null,"report_identity":.null,"source_match":.null,"source_weekly":.null,"season_advanced":.bool(false),"detail":.object([:]),"active_match":match.reference.json,"active_weekly":.null]))
        let prepared=try h.store.preflightBackend(capture:try h.store.captureCurrent(),descriptor:descriptor,result:dismissed,outcome:outcome)
        _=try h.store.reservePrepared(prepared,authorize:{});try h.store.stagePrepared(prepared,authorize:{});_=try h.store.finishBackend(prepared.command,authorize:{})
        var c=try controller(h),snapshot=try await resume(c,h),before=try h.store.captureCurrent(),evidence=try h.evidence(),bytes=try T.bytes(before.currentRecord!)
        try check(before.currentRecord?.world.state["living"]?["manager"]?["status"] == .string("unemployed") && snapshot["capabilities"]?["processWeekly"] == .bool(true),"dismissed owned match advertises its owed weekly interval")
        c.invalidate();try h.reopen();c=try controller(h);snapshot=try await resume(c,h);let reopened=try h.store.captureCurrent()
        try check(reopened.account.revision==before.account.revision && (try T.bytes(reopened.currentRecord!))==bytes && (try h.evidence())==evidence && snapshot["capabilities"]?["processWeekly"] == .bool(true),"cold resume preserves same-revision dismissed weekly capability")
        var fields=try args(h);let reply=await c.execute(try request("processLocalWeekly",fields),origin:origin),weekly=try value(reply,"dismissed processLocalWeekly"),settled=try h.store.captureCurrent()
        try check(reply.committed && settled.account.revision==before.account.revision+2 && settled.currentRecord?.world.state["living"]?["manager"]?["status"] == .string("unemployed") && weekly["capabilities"]?["acknowledgeWeekly"] == .bool(true),"dismissed owned weekly settles once without reemployment")
        evidence=try h.evidence();fields=try args(h);let duplicate=await c.execute(try request("processLocalWeekly",fields),origin:origin)
        try check(!duplicate.isSuccess && duplicate.wire["error"]?["code"] == .string("unsupportedProgression") && (try h.evidence())==evidence,"dismissed weekly duplicate rejects before acceptance without write")
        fields=try args(h);let ackReply=await c.execute(try request("acknowledgeLocalWeekly",fields),origin:origin),ack=try value(ackReply,"dismissed acknowledgeLocalWeekly"),acknowledged=try h.store.captureCurrent()
        try check(ackReply.committed && acknowledged.account.revision==settled.account.revision+2 && acknowledged.currentRecord?.world.state["living"]?["manager"]?["status"] == .string("unemployed") && ["office","requiredChoices"].contains(ack["continuation"]?.string),"dismissed weekly acknowledgement preserves unemployment and exits presentation")
        print("PASS076-WEEKLY revision=\(before.account.revision) reopened=\(reopened.account.revision) settled=\(settled.account.revision) acknowledged=\(acknowledged.account.revision)")
    }
    final class PreservedHarness:Frontend076Harness {
        let root:URL,claims:T.Claims,assets:T.Assets,source:URL,expectedHash:String
        var store:LocalSQLiteGameStore,authority:LocalBackendAuthority
        init(_ assets:T.Assets,source:URL,expectedHash:String)throws {
            let sourceBytes=try Data(contentsOf:source);try check(GameDataBundle.hash(sourceBytes)==expectedHash,"preserved checkpoint source hash")
            let root=try T.temporary(),namespace=root.appendingPathComponent("gaffer-sqlite-"+T.account,isDirectory:true)
            try FileManager.default.createDirectory(at:namespace,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            let target=namespace.appendingPathComponent("game.sqlite");try FileManager.default.copyItem(at:source,to:target);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:target.path)
            try check(GameDataBundle.hash(try Data(contentsOf:target))==expectedHash,"disposable checkpoint copy exact")
            let db=try LocalSQLiteConnection(atTrustedURL:target,creationPolicy:.readOnlyExisting,protection:.temporaryTestPOSIX);defer{try? db.close()}
            guard let row=try db.head(.current)else{throw T.Failure.assertion("preserved current head")};let head=try LocalSQLiteHeadCodec.decode(row),claims=T.Claims()
            let claim=try LocalAccountClaim(accountKey:T.account,genesisID:head.genesisID,phase:.ready,revision:head.revision,headHash:row.hash)
            claims.replaceFixtureData(try claim.json.encoded(maximumBytes:4096))
            let store=try LocalSQLiteGameStore(root:root,accountKey:T.account,claims:claims,protection:.temporaryTestPOSIX),authority=try assets.bootstrap.makeAuthority(store:store)
            self.root=root;self.claims=claims;self.assets=assets;self.source=source;self.expectedHash=expectedHash;self.store=store;self.authority=authority
            _=try store.library()
        }
        func reopen()throws{store=try LocalSQLiteGameStore(root:root,accountKey:T.account,claims:claims,protection:.temporaryTestPOSIX);authority=try assets.bootstrap.makeAuthority(store:store)}
        func evidence()throws->String{try T.evidence(store:store,claimData:claims.exported())}
        func close(){T.remove(root)}
        func sourceUnchanged()throws->Bool{GameDataBundle.hash(try Data(contentsOf:source))==expectedHash}
    }
    static func employmentStep(_ snapshot:V,_ caps:Set<String>,_ c:LocalBackendFrontendController,_ h:any Frontend076Harness)async throws->V {
        let search=snapshot["living"]?["job_search"]
        if caps.contains("acknowledgeAppointment"),let id=search?["appointment_announcement"]?["appointment_id"]?.string {employment+=1;return try await mutate("acknowledgeAppointment","acknowledgeLocalAppointment",["appointmentID":.string(id)],snapshot:snapshot,c:c,h:h)}
        if caps.contains("respondJobOffer"),let id=search?["offer"]?["offer_id"]?.string {employment+=1;return try await mutate("respondJobOffer","respondLocalJobOffer",["offerID":.string(id),"accept":.bool(true)],snapshot:snapshot,c:c,h:h)}
        if caps.contains("respondApproach"),let row=search?["approaches"]?.array?.first(where:{$0["status"] == .string("pending")}),let id=row["approach_id"]?.string {employment+=1;return try await mutate("respondApproach","respondLocalApproach",["approachID":.string(id),"accept":.bool(true)],snapshot:snapshot,c:c,h:h)}
        if caps.contains("applyJob"),let name=snapshot["living"]?["vacancies"]?.array?.compactMap(\.string).first(where:{!$0.isEmpty}) {employment+=1;return try await mutate("applyJob","applyLocalJob",["clubName":.string(name)],snapshot:snapshot,c:c,h:h)}
        if caps.contains("advanceUnemployedWeek"){employment+=1;return try await mutate("advanceUnemployedWeek","advanceLocalUnemployedWeek",[:],snapshot:snapshot,c:c,h:h)}
        throw T.Failure.assertion("unhandled unemployed recovery \(caps.sorted())")
    }
    static func preservedUnemployedContract(_ assets:T.Assets,source:URL,expectedHash:String,continueSeason:Bool=false)async throws {
        let h=try PreservedHarness(assets,source:source,expectedHash:expectedHash);defer{h.close()};var c=try controller(h),snapshot=try await resume(c,h),capture=try h.store.captureCurrent(),initial=try invariants(h)
        try check(capture.account.revision==195 && capture.currentRecord?.continuation == .matchPresentation && capture.currentRecord?.world.state["living"]?["manager"]?["status"] == .string("unemployed"),"preserved dismissed match checkpoint exact")
        try check(try capabilities(snapshot).contains("processWeekly"),"preserved checkpoint advertises owed weekly")
        snapshot=try await mutate("processWeekly","processLocalWeekly",[:],snapshot:snapshot,c:c,h:h);snapshot=try await mutate("acknowledgeWeekly","acknowledgeLocalWeekly",[:],snapshot:snapshot,c:c,h:h);capture=try h.store.captureCurrent()
        var caps=try capabilities(snapshot)
        try check(capture.account.revision==199 && capture.currentRecord?.continuation == .office && snapshot["living"]?["manager"]?["status"] == .string("unemployed"),"rev199 is unemployed Office")
        try check(caps.contains("advanceUnemployedWeek") && caps.contains("applyJob") && snapshot["living"]?["vacancies"]?.array?.contains(.string("Luton Town")) == true,"rev199 advertises real recovery actions and vacancy")
        let evidence=try h.evidence(),bytes=try T.bytes(capture.currentRecord!);c.invalidate();try h.reopen();c=try controller(h);snapshot=try await resume(c,h);let reopened=try h.store.captureCurrent()
        try check(reopened.account.revision==199 && (try h.evidence())==evidence && (try T.bytes(reopened.currentRecord!))==bytes,"rev199 cold resume exact")
        caps=try capabilities(snapshot);snapshot=try await employmentStep(snapshot,caps,c,h);caps=try capabilities(snapshot)
        try check(caps.contains("respondJobOffer") && snapshot["living"]?["job_search"]?["offer"]?["offer_id"]?.string != nil,"actual vacancy application creates exact offer")
        snapshot=try await employmentStep(snapshot,caps,c,h);caps=try capabilities(snapshot)
        try check(snapshot["living"]?["manager"]?["status"] == .string("employed") && caps.contains("acknowledgeAppointment"),"exact offer acceptance re-employs with appointment")
        snapshot=try await employmentStep(snapshot,caps,c,h);caps=try capabilities(snapshot)
        try check(snapshot["living"]?["manager"]?["status"] == .string("employed") && snapshot["living"]?["job_search"]?["appointment_announcement"] == .null && caps.contains("playMatch"),"appointment acknowledgement resumes season")
        try check(try h.sourceUnchanged(),"preserved checkpoint remains byte exact")
        print("PASS076-UNEMPLOYED sourceRevision=195 officeRevision=199 recoveredRevision=\(try h.store.library().revision) club=\(snapshot["living"]?["manager"]?["club_name"]?.string ?? "") sourceUnchanged=true")
        guard continueSeason else{return}
        try check(try h.store.library().revision==205,"continuation begins at recovered revision 205")
        watched=true
        try await traverse(h,controller:c,snapshot:snapshot,initialSeason:1,initial:initial,mutationCeiling:124)
    }
    static func preservedFinalRolloverContract(_ assets:T.Assets,source:URL,expectedHash:String)async throws {
        let h=try PreservedHarness(assets,source:source,expectedHash:expectedHash);defer{h.close()};let c=try controller(h),snapshot=try await resume(c,h),capture=try h.store.captureCurrent(),initial=try invariants(h)
        try check(capture.account.revision==291 && capture.currentRecord?.world.state["calendar"]?["season"] == .integer(1) && capture.currentRecord?.world.state["calendar"]?["stage"] == .string("in-season"),"preserved final-rollover checkpoint exact")
        watched=true
        try await traverse(h,controller:c,snapshot:snapshot,initialSeason:1,initial:initial,mutationCeiling:16)
        try check(try h.sourceUnchanged(),"preserved final-rollover checkpoint remains byte exact")
        print("PASS076-ROLLOVER sourceRevision=291 finalRevision=\(try h.store.library().revision) seasonReview=\(sawSeasonReview) finalAcknowledged=\(finalAcknowledged) sourceUnchanged=true")
    }
    static func play(_ snapshot:V,_ c:LocalBackendFrontendController,_ h:any Frontend076Harness)async throws->V{let target=try nextFixture(h),w=try world(h),human=Int(w.state["human_club_key"]!.integer!),formation=w.state["clubs"]!.array![human]["default_formation"]!.string!;var adviceFields=try args(h);adviceFields["formation"] = .string(formation);let adviceReply=await c.execute(try request("localTeamAdvice",adviceFields),origin:origin),advice=try value(adviceReply,"localTeamAdvice");try check(!adviceReply.committed,"advice read only");let selection=target.1 ? advice["selection"]! : try neutral(advice["selection"]!);let mode=target.1 && !watched ? "full":"instant";if mode=="full"{watched=true};matches+=1;return try await mutate("playMatch","playLocalMatch",["fixtureIndex":.integer(Int64(target.0)),"selection":selection,"playbackMode":.string(mode)],snapshot:snapshot,c:c,h:h)}
    static func choice(_ snapshot:V,_ caps:Set<String>,_ c:LocalBackendFrontendController,_ h:any Frontend076Harness)async throws->V{if caps.contains("keepOffersOpen"){choices+=1;return try await mutate("keepOffersOpen","keepLocalOffersOpen",[:],snapshot:snapshot,c:c,h:h)};let w=try world(h);if caps.contains("renewExpiredPlayer") || caps.contains("releaseExpiredPlayer"){let human=w.state["human_club_key"]!,players=w.state["players"]!.array!,player=try players.first{try $0["club_key"] == human && LocalContractClock.isExpired(w,player:$0)};guard let key=player?["player_key"] else{throw T.Failure.assertion("expired capability target")};choices+=1;return try await mutate("releaseExpiredPlayer","releaseLocalExpiredPlayer",["selectionKey":key],snapshot:snapshot,c:c,h:h)};if caps.contains("signTrialist") || caps.contains("releaseTrialist"){guard let key=w.state["living"]?["youth"]?["trialists"]?.array?.first(where:{$0["review_pending"] == .bool(true)})?["trialist_key"] else{throw T.Failure.assertion("trialist capability target")};choices+=1;return try await mutate("releaseTrialist","releaseLocalTrialist",["trialistKey":key],snapshot:snapshot,c:c,h:h)};throw T.Failure.assertion("unhandled advertised choice \(caps.sorted())")}
    static func traverse(_ h:any Frontend076Harness,controller initialController:LocalBackendFrontendController,snapshot initialSnapshot:V,initialSeason:Int,initial:Invariants,mutationCeiling:Int)async throws {
        var c=initialController,snapshot=initialSnapshot
        while mutations<mutationCeiling {let state=try seasonStage(h),caps=try capabilities(snapshot);try check(state.0==initialSeason || state.0==initialSeason+1,"season increments at most once");if state.0==initialSeason+1 && state.1=="preseason-weeks" {
                let report=snapshot["presentation"]?["report"]
                try check(snapshot["continuation"] == .string("matchPresentation") && caps.contains("acknowledgeWeekly") && !caps.contains("processWeekly"),"atomic rollover retains final match presentation for acknowledgement")
                try check(report?["season_advanced"] == .bool(true) && report?["season_completed"] == .bool(true) && report?["season_finance"]?.object != nil && report?["season_review"]?.object != nil && report?["season_review"]?["movements"]?.array != nil,"atomic rollover exposes visible finance and season review")
                try check(watched && matches>0 && acknowledgements>0,"complete traversal milestones")
                sawSeasonReview=true;let before=try h.store.captureCurrent();acknowledgements+=1;snapshot=try await mutate("acknowledgeWeekly","acknowledgeLocalWeekly",[:],snapshot:snapshot,c:c,h:h);let after=try h.store.captureCurrent(),afterState=try seasonStage(h)
                try check(after.account.revision==before.account.revision+2 && afterState.0==initialSeason+1 && afterState.1=="preseason-weeks" && !((try capabilities(snapshot)).contains("acknowledgeWeekly")),"one final acknowledgement preserves exactly-once rollover")
                let evidence=try h.evidence(),fields=try args(h),duplicate=await c.execute(try request("acknowledgeLocalWeekly",fields),origin:origin)
                try check(!duplicate.isSuccess && duplicate.wire["error"]?["code"] == .string("unsupportedProgression") && (try h.evidence())==evidence,"duplicate final acknowledgement rejects without another rollover")
                finalAcknowledged=true;try coherent(h,initial);break
            }
            if caps.contains("processWeekly"){weeklies+=1;snapshot=try await mutate("processWeekly","processLocalWeekly",[:],snapshot:snapshot,c:c,h:h)}
            else if caps.contains("acknowledgeWeekly"){acknowledgements+=1;snapshot=try await mutate("acknowledgeWeekly","acknowledgeLocalWeekly",[:],snapshot:snapshot,c:c,h:h)}
            else if caps.contains("keepOffersOpen") || caps.contains("renewExpiredPlayer") || caps.contains("releaseExpiredPlayer") || caps.contains("signTrialist") || caps.contains("releaseTrialist"){snapshot=try await choice(snapshot,caps,c,h)}
            else if snapshot["living"]?["manager"]?["status"] == .string("unemployed") || caps.contains("acknowledgeAppointment"){snapshot=try await employmentStep(snapshot,caps,c,h)}
            else if caps.contains("advancePreseasonWeek"){preseason+=1;snapshot=try await mutate("advancePreseasonWeek","advanceLocalPreseasonWeek",[:],snapshot:snapshot,c:c,h:h)}
            else if caps.contains("playMatch"){snapshot=try await play(snapshot,c,h)}
            else{throw T.Failure.assertion("dead-end revision=\(try h.store.library().revision) season=\(state.0) stage=\(state.1) continuation=\(state.2) caps=\(caps.sorted())")}
            try coherent(h,initial)
            if mutations%8==0 {let evidence=try h.evidence(),before=try h.store.captureCurrent(),bytes=try T.bytes(before.currentRecord!);c.invalidate();try h.reopen();c=try controller(h);snapshot=try await resume(c,h);let after=try h.store.captureCurrent();try check(try h.evidence()==evidence && after.account.revision==before.account.revision && (try T.bytes(after.currentRecord!))==bytes,"cold checkpoint durable exact resume");reopens+=1;print("CHECKPOINT076 mutations=\(mutations) revision=\(after.account.revision) reopens=\(reopens)")}
        }
        let final=try seasonStage(h);try check(final.0==initialSeason+1 && final.1=="preseason-weeks" && sawSeasonReview && finalAcknowledged,"returned through visible season review to next preseason exactly once");try coherent(h,initial);print("PASS076 assertions=\(T.assertions) mutations=\(mutations) matches=\(matches) weeklies=\(weeklies) acknowledgements=\(acknowledgements) preseason=\(preseason) choices=\(choices) employment=\(employment) reopens=\(reopens) watched=\(watched) seasonReview=\(sawSeasonReview) finalAcknowledged=\(finalAcknowledged) noPHP/no-live-profile/no-completeSeason")
    }
    static func main()async throws{setbuf(stdout,nil);guard [2,3,5].contains(CommandLine.arguments.count)else{throw T.Failure.assertion("usage")};let assets=try T.Assets(repo:URL(fileURLWithPath:CommandLine.arguments[1]));if CommandLine.arguments.count>2{switch CommandLine.arguments[2]{case "--selection-contract":try await targetFixtureAdviceContract(assets);case "--dismissed-weekly-contract":try await dismissedWeeklyContract(assets);case "--preserved-unemployed-contract","--preserved-continuation":guard CommandLine.arguments.count==5 else{throw T.Failure.assertion("usage")};try await preservedUnemployedContract(assets,source:URL(fileURLWithPath:CommandLine.arguments[3]),expectedHash:CommandLine.arguments[4],continueSeason:CommandLine.arguments[2]=="--preserved-continuation");case "--preserved-final-rollover":guard CommandLine.arguments.count==5 else{throw T.Failure.assertion("usage")};try await preservedFinalRolloverContract(assets,source:URL(fileURLWithPath:CommandLine.arguments[3]),expectedHash:CommandLine.arguments[4]);default:throw T.Failure.assertion("usage")};return};let h=try T.Harness(assets);defer{h.close()};_=try h.create(name:"QA076 full season",club:"Liverpool",seed:18241);let c=try controller(h),snapshot=try await resume(c,h),initial=try invariants(h),initialSeason=try seasonStage(h).0;try coherent(h,initial);try await traverse(h,controller:c,snapshot:snapshot,initialSeason:initialSeason,initial:initial,mutationCeiling:220)
    }
}
