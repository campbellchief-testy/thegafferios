import Foundation

final class Claims: LocalAccountClaimStore {
    var value:LocalAccountClaim?, loadError:LocalStoreFailure?
    func load(accountKey:String) throws -> LocalAccountClaim? { if let error = loadError { throw error }; return value }
    func addInitializing(_ claim:LocalAccountClaim) throws { guard value == nil else { throw LocalStoreFailure.claimUnavailable }; value = claim }
    func replace(expected:LocalAccountClaim,with next:LocalAccountClaim) throws { guard value == expected else { throw LocalStoreFailure.claimUnavailable }; value = next }
}
final class Faults {
    var point:LocalStoreFaultPoint?, hook:((LocalStoreFaultPoint)->Void)?, remaining = 1
    func call(_ point:LocalStoreFaultPoint) throws { hook?(point); if self.point == point { remaining -= 1; if remaining == 0 { self.point = nil; remaining = 1; throw LocalStoreFailure.persistenceFailed } } }
}
@main struct ControllerTests {
    static var count = 0
    static var captured:[LocalJSONValue] = []
    static func check(_ condition:Bool,_ message:String) throws { count += 1; if !condition { throw TestFailure(message:message) } }
    struct TestFailure:Error { let message:String }
    static func rejected(_ reply:LocalControllerReply) -> Bool { if case .rejectedBeforeAcceptance = reply { return true }; return false }
    static func unknown(_ reply:LocalControllerReply,stage:String? = nil) -> Bool {
        if let stage = stage { captured.append(.object(["id":.string(stage),"reply":reply.wireEnvelope])) }
        if case .outcomeUnknown = reply { return true }; return false
    }
    static func value(_ reply:LocalControllerReply,stage:String? = nil) throws -> LocalJSONValue {
        guard let envelope = reply.successEnvelope, let value = envelope["value"] else { throw TestFailure(message:"expected value, got \(reply)") }
        if let stage = stage { captured.append(.object(["id":.string(stage),"reply":envelope])) }
        return value
    }
    static func writeCapture(_ args:[String],part:String? = nil) throws {
        guard let path = ProcessInfo.processInfo.environment["GAFFER_CONTROLLER_CAPTURE"] else { return }
        // Development test executable only. Source hashes are NOT the production ruleManifest binding.
        let repo = URL(fileURLWithPath:args[5],isDirectory:true)
        let paths = ["app/apple/LocalController/LocalActionPlan.swift","app/apple/LocalController/LocalGameController.swift","app/apple/LocalController/LocalSnapshotAssembler.swift","app/apple/LocalController/LocalContinuationRules.swift","app/apple/LocalGameEngine/LocalStore/LocalGameStore.swift","app/apple/LocalControllerTests/LocalGameControllerTests.swift","app/apple/test-native-local-game-controller.sh","app/apple/LocalController/README.md","app/apple/LocalNextFriendly012/LocalNextFriendly.swift"]
        var pins:[String:LocalJSONValue] = [:]
        for path in paths { pins[path] = .string(GameDataBundle.hash(try Data(contentsOf:repo.appendingPathComponent(path)))) }
        let payload = LocalJSONValue.object(["schema_version":.integer(1),"producer":.object(["mode":.string(args.contains("--next-flow") ? "next-friendly012-"+(part ?? "unpartitioned") : args.contains("--domain-error-only") ? "domain-error-only" : args.contains("--validation-only") ? "validation-only" : args.contains("--choice-only") ? "choice-only" : "default-combined"),"source_revision":.string(ProcessInfo.processInfo.environment["GAFFER_CONTROLLER_SOURCE_REVISION"] ?? "isolated-controller010-candidate"),"source_pins":.object(pins),"world_bundle_sha256":.string(GameDataBundle.sha256),"countries_sha256":.string(LocalCountryCatalogue.sha256),"choice_oracle_sha256":.string("dab62971f071ebdb3343b2f98252ec52890151929c4b088bcd67b0744a0f46de"),"aftermath_oracle_sha256":.string("4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7"),"compatibility_binding":.string("injected test-only manifest; not a release rule identity")]),"cases":.array(captured)])
        let bytes = try payload.encoded(maximumBytes:128*1024*1024)
        let destination = part.map{URL(fileURLWithPath:path).deletingPathExtension().path+"-"+$0+".json"} ?? path
        try bytes.write(to:URL(fileURLWithPath:destination),options:.atomic)
        print("CAPTURE \(URL(fileURLWithPath:destination).lastPathComponent) bytes=\(bytes.count) cases=\(captured.count)");fflush(stdout)
    }
    static func throwsError(_ body:() throws -> Void) throws { do { try body() } catch { count += 1; return }; throw TestFailure(message:"expected throw") }
    /// Test-only extraction of selected actual source contexts, not production input or expected-result replay.
    /// Source pins + selected canonical hashes preserve exact integer/array semantics (source float counts are zero).
    static func selected(_ path:String,hash:String,select:([String:Any]) throws -> Any) throws -> LocalJSONValue {
        let bytes:Data = try autoreleasepool {
            let data = try Data(contentsOf:URL(fileURLWithPath:path))
            guard GameDataBundle.hash(data) == hash, let root = try JSONSerialization.jsonObject(with:data) as? [String:Any] else { throw TestFailure(message:"actual source fixture pin") }
            return try JSONSerialization.data(withJSONObject:select(root),options:[.sortedKeys,.withoutEscapingSlashes])
        }
        return try LocalJSONValue.decode(bytes,maximumBytes:32*1024*1024)
    }
    static func mutate(_ value:LocalJSONValue,path:[LocalJSONValue],replacement:LocalJSONValue?,remove:Bool) throws -> LocalJSONValue {
        guard let first = path.first else { guard let v = replacement, !remove else { throw TestFailure(message:"invalid mutation root") }; return v }
        if let key = first.string, var object = value.object {
            if path.count == 1 {
                if remove { object.removeValue(forKey:key) }
                else { guard let v = replacement else { throw TestFailure(message:"missing actual replacement") }; object[key] = v }
            }
            else { guard let child = object[key] else { throw TestFailure(message:"missing actual mutation path") }; object[key] = try mutate(child,path:Array(path.dropFirst()),replacement:replacement,remove:remove) }
            return .object(object)
        }
        if let n = first.integer, var array = value.array, n >= 0 && n < array.count {
            if path.count == 1 && remove { array.remove(at:Int(n)) }
            else { array[Int(n)] = try mutate(array[Int(n)],path:Array(path.dropFirst()),replacement:replacement,remove:remove) }
            return .array(array)
        }
        throw TestFailure(message:"invalid actual mutation path")
    }
    static func guardControls(_ record:LocalCareerRecord) throws {
        try LocalContinuationRules.validate(record); count += 1
        let changes:[([LocalJSONValue],LocalJSONValue)] = [
            ([.string("calendar"),.string("season")],.integer(2)),
            ([.string("calendar"),.string("stage")],.string("league")),
            ([.string("calendar"),.string("tick")],.integer(2)),
            ([.string("calendar"),.string("contract_tick")],.integer(2)),
            ([.string("economy"),.string("market_tick")],.integer(2)),
            ([.string("calendar"),.string("friendly_club_key")],.integer(1)),
            ([.string("calendar"),.string("friendly_results"),.integer(0),.string("away_club_key")],.integer(0)),
            ([.string("calendar"),.string("friendly_match_reports"),.integer(0),.string("fixture_date")],.string("2026-01-01")),
            ([.string("living"),.string("manager"),.string("status")],.string("unemployed"))]
        for (path,value) in changes {
            let world = try LocalWorldState(state:mutate(record.world.state,path:path,replacement:value,remove:false))
            let changed = try LocalCareerRecord(careerID:record.careerID,name:record.name,world:world,selection:record.selection,report:record.report,compact:record.compact,weekly:record.weekly,continuation:record.continuation)
            try throwsError { try LocalContinuationRules.validate(changed) }
        }
        for (key,value) in [("competition_round",LocalJSONValue.integer(2)),("fixture_date",.string("2026-01-01")),("away_club",.string("Wrong source")),("final_seed",.integer(-1))] {
            var report = record.report!.object!; report[key] = value
            let changed = try LocalCareerRecord(careerID:record.careerID,name:record.name,world:record.world,selection:record.selection,report:.object(report),compact:record.compact,weekly:record.weekly,continuation:record.continuation)
            try throwsError { try LocalContinuationRules.validate(changed) }
        }
    }
    static func actualExpiredChoice(root:URL,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding,choicePath:String,aftermathPath:String,validateOnly:Bool = false,domainOnly:Bool = false) async throws {
        print("STEP actual captured derived-expiry choice context"); fflush(stdout)
        let actual = try selected(choicePath,hash:"dab62971f071ebdb3343b2f98252ec52890151929c4b088bcd67b0744a0f46de") { root in
            let contexts = root["contexts"] as! [String:Any], cases = root["cases"] as! [[String:Any]]
            guard let item = cases.first(where:{$0["id"] as? String == "renew-reject-then-explicit-agree"}) else { throw TestFailure(message:"actual choice case missing") }
            return ["context":contexts["expired"]!,"case":item]
        }
        let reports = try selected(aftermathPath,hash:"4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7") { root in
            let rows = root["cases"] as! [[String:Any]]
            guard let item = rows.first(where:{$0["id"] as? String == "derived-owned-and-ai-expiry-tick1"}) else { throw TestFailure(message:"actual aftermath case missing") }
            return ["report":item["expected_report"]!,"selection":item["actual_selection"]!,"weekly":item["expected_weekly_return"]!,"postMatch":item["expected_post_match_world"]!,"postMatchSHA":item["post_match_sha256"]!]
        }
        var world = actual["context"]!["world"]!
        try check(.string(GameDataBundle.hash(try world.encoded())) == actual["context"]?["canonical_sha256"],"actual source context exact")
        let compact = world["calendar"]!["friendly_match_reports"]!.array![0]
        let item = actual["case"]!
        for mutation in item["input"]!["declared_mutations"]!.array! {
            world = try mutate(world,path:mutation["path"]!.array!,replacement:mutation["value"],remove:mutation["remove"] == .bool(true))
        }
        try check(.string(GameDataBundle.hash(try world.encoded())) == item["pre_world_sha256"],"labelled derived source input exact")
        var selection = reports["selection"]!.object!; selection["individual_tactics"] = .object([:]); selection["planned_substitutions"] = .array([])
        let id = UUID().uuidString.lowercased(), claims = Claims()
        let store = try LocalGameStore(root:root,accountKey:String(repeating:"d",count:64),claims:claims)
        _ = try store.openAccount()
        // Explicit test setup imports an already captured real source checkpoint. No controller/world-injection API exists.
        let record = try LocalCareerRecord(careerID:id,name:"Actual source expiry",world:LocalWorldState(state:world),selection:.object(selection),report:reports["report"],compact:compact,weekly:reports["weekly"],continuation:.requiredChoices)
        try LocalContinuationRules.validate(record)
        try guardControls(record)
        let postMatch = try LocalWorldState(state:reports["postMatch"]!)
        try check(.string(GameDataBundle.hash(try postMatch.state.encoded())) == reports["postMatchSHA"],"actual postmatch input exact")
        let due = try LocalCareerRecord(careerID:id,name:record.name,world:postMatch,selection:.object(selection),report:reports["report"],compact:postMatch.state["calendar"]!["friendly_match_reports"]!.array![0],continuation:.weeklyDue)
        try LocalContinuationRules.validate(due)
        try check(try LocalSnapshotAssembler.presentation(due) == .object(["kind":.string("full"),"report":reports["report"]!]),"weeklyDue retains actual report payload")
        try check(LocalControllerReply.outcomeUnknown.successEnvelope == nil,"failure cannot serialize as successful snapshot")
        if validateOnly { return }
        let prepared = try store.preflight(capture:store.captureCurrent(),action:.createCareer,careerID:id,input:.object(["testSource":.string("actual-D-derived-expiry")]),result:record)
        _ = try store.reservePrepared(prepared,authorize:{}); try store.stagePrepared(prepared,authorize:{}); _ = try store.finish(prepared.command)
        let controller = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding), origin = controller.context.current()
        let steps = item["steps"]!.array!, initialRevision = try store.captureCurrent().account.revision
        func action(_ step:LocalJSONValue) -> LocalGameAction { let a = step["arguments"]!; return .renew(playerKey:Int(a["player_key"]!.integer!),wage:Int(a["weekly_wage_minor_units"]!.integer!),years:Int(a["years"]!.integer!),fee:Int(a["signing_fee_minor_units"]!.integer!)) }
        let targetKey = Int(steps[0]["arguments"]!["player_key"]!.integer!)
        try check(try LocalContractDecisions.quote(world:record.world,playerKey:targetKey) == steps[0]["quote_before"],"actual eligible target/quote before invalid terms")
        let headURL = root.appendingPathComponent(String(repeating:"d",count:64)).appendingPathComponent("account.json")
        let headBefore = try Data(contentsOf:headURL), claimBefore = claims.value
        if case .rejectedBeforeAcceptance("invalidTerms") = await controller.perform(.renew(playerKey:targetKey,wage:1,years:0,fee:0),careerID:id,expectedAccountRevision:initialRevision,origin:origin) { count += 1 }
        else { throw TestFailure(message:"eligible actual domain must reject years0 before acceptance") }
        let unchanged = try store.captureCurrent()
        try check(try Data(contentsOf:headURL) == headBefore && claims.value == claimBefore && unchanged.currentRecord == record && unchanged.account.balance == 500 && unchanged.account.revision == initialRevision && unchanged.account.pending == nil,"thrown domain terms preserve exact head/world/credits/claim/no pending")
        if domainOnly { return }
        _ = try value(await controller.perform(action(steps[0]),careerID:id,expectedAccountRevision:initialRevision,origin:origin),stage:"actual-derived-renewal-rejected")
        var saved = try store.captureCurrent()
        try check(saved.currentRecord!.world.state == steps[0]["expected_world"],"actual full rejected-renewal state")
        try check(.string(GameDataBundle.hash(try saved.currentRecord!.world.state.encoded())) == steps[0]["committed_world_sha256"],"actual rejection canonical hash")
        try check(saved.currentRecord!.world.state["economy"]?["last_contract_outcome"]?["status"] == .string("rejected"),"business rejection saved successfully")
        try check(rejected(await controller.perform(action(steps[0]),careerID:id,expectedAccountRevision:initialRevision,origin:origin)),"original offer cannot commit twice")
        try check(try store.captureCurrent().account.revision == saved.account.revision,"stale offer leaves attempts unchanged")
        let agreedRevision = saved.account.revision
        try check((steps[1]["arguments"]?["signing_fee_minor_units"]?.integer ?? 0) > 0,"actual positive signing fee")
        _ = try value(await controller.perform(action(steps[1]),careerID:id,expectedAccountRevision:agreedRevision,origin:origin),stage:"actual-derived-renewal-agreed")
        saved = try store.captureCurrent()
        try check(saved.currentRecord!.world.state == steps[1]["expected_world"],"actual full agreed fee/contract state")
        try check(.string(GameDataBundle.hash(try saved.currentRecord!.world.state.encoded())) == steps[1]["committed_world_sha256"],"actual agreed canonical hash")
        try check(saved.account.balance == 500 && saved.currentRecord!.world.state["economy"]?["last_contract_outcome"]?["status"] == .string("agreed"),"actual choice fee not account credits")
        let restart = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
        _ = try value(await restart.inspect(origin:restart.context.current()))
        try check(try store.captureCurrent().account.revision == saved.account.revision && store.resumeCurrent() == saved.currentRecord!,"choice restart coherent/free")
    }
    static func freshGuardControls(_ bundle:GameDataBundle) throws {
        let fresh = try LocalWorldFactory(bundle:bundle).create(baseSeed:0)
        let id = UUID().uuidString.lowercased()
        try check(fresh.state["managed_matches_played"] == nil,"actual factory omits prematch counter")
        try LocalContinuationRules.validate(LocalCareerRecord(careerID:id,name:"Fresh control",world:fresh)); count += 1
        // Labelled one-field type controls. These are not claimed as captured production worlds.
        for value in [LocalJSONValue.null,.integer(0)] {
            var state = fresh.state.object!; state["managed_matches_played"] = value
            try LocalContinuationRules.validate(LocalCareerRecord(careerID:id,name:"Derived fresh counter",world:LocalWorldState(state:.object(state)))); count += 1
        }
        for value in [LocalJSONValue.bool(false),.string("0"),.integer(1)] {
            var state = fresh.state.object!; state["managed_matches_played"] = value
            let record = try LocalCareerRecord(careerID:id,name:"Derived invalid counter",world:LocalWorldState(state:.object(state)))
            try throwsError { try LocalContinuationRules.validate(record) }
        }
    }
    static func conformanceControls(bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) async throws {
        print("STEP C2/F1 original-attempt conformance"); fflush(stdout)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-conformance-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let key = String(repeating:"f",count:64), claims = Claims(), faults = Faults()
        let store = try LocalGameStore(root:root,accountKey:key,claims:claims,fault:{try faults.call($0)})
        let controller = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding), origin = controller.context.current()
        func failure(_ reply:LocalControllerReply,_ code:String,_ disposition:String) throws {
            let e = reply.wireEnvelope
            try check(e["kind"] == .string(disposition == "rejectedBeforeAcceptance" ? "rejectedBeforeAcceptance" : "unavailableRead") && e["error"]?["code"] == .string(code) && e["error"]?["disposition"] == .string(disposition),"fixed category \(code)/\(disposition)")
        }
        try failure(await controller.inspect(origin:origin,library:true),"uninitializedStore","readUnavailable")
        try check(claims.value == nil,"read never grants missing account")
        // Opening witness is chosen under Store lock BEFORE its original claim write can throw.
        faults.point = .afterClaimAdd
        try check(unknown(await controller.open(origin:origin)),"opening claim publication uncertain")
        let opening = try value(await controller.inspect(origin:origin,library:true))
        try check(opening["credits"]?["balance"] == .integer(500) && claims.value?.revision == 1,"exact original genesis/grant reconciliation")
        let id = UUID().uuidString.lowercased(), world = try LocalWorldFactory(bundle:bundle).create(baseSeed:3)
        let record = try LocalCareerRecord(careerID:id,name:"Conformance generated",world:world)
        func rawSave(_ action:LocalStoredAction = .saveCareer,career:String? = nil,result:LocalCareerRecord? = nil) throws {
            let row = result ?? record, handle = career ?? id
            let p = try store.preflight(capture:store.captureCurrent(),action:action,careerID:handle,input:.object(["test_setup":.bool(true)]),result:row)
            _ = try store.reservePrepared(p,authorize:{}); try store.stagePrepared(p,authorize:{}); _ = try store.finish(p.command)
        }
        try rawSave(.createCareer)
        try failure(await controller.load(careerID:UUID().uuidString.lowercased(),expectedAccountRevision:store.library().revision,origin:origin),"unknownCareer","rejectedBeforeAcceptance")
        let headURL = root.appendingPathComponent(key).appendingPathComponent("account.json")
        let baselineBytes = try Data(contentsOf:headURL), baselineClaim = claims.value
        for (error,code) in [(LocalStoreFailure.inaccessible,"protectedDataUnavailable"),(.claimUnavailable,"claimUnavailable"),(.corrupt,"corruptStore"),(.uninitialized,"uninitializedStore")] {
            claims.loadError = error
            try failure(await controller.inspect(origin:origin,library:true),code,"readUnavailable")
            try failure(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:3,origin:origin),code,"readUnavailable")
            claims.loadError = nil
        }
        try check(try Data(contentsOf:headURL) == baselineBytes && claims.value == baselineClaim,"availability failures preserve head/claim")
        try Data("not valid JSON".utf8).write(to:headURL,options:.atomic)
        try failure(await controller.inspect(origin:origin,library:true),"corruptStore","readUnavailable")
        try failure(await controller.open(origin:origin),"corruptStore","readUnavailable")
        try check(claims.value == baselineClaim,"corruption never regrants")
        try baselineBytes.write(to:headURL,options:.atomic)
        // No candidate/head publication: exactly old state is a proved nonacceptance.
        var before = try store.captureCurrent()
        faults.point = .beforeHeadReplace
        try check(unknown(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:before.account.revision,origin:origin)),"uncertain before reserve publication")
        _ = try value(await controller.inspect(origin:origin,library:true))
        try check(try store.captureCurrent().sameHead(as:before),"exact old source recognized")
        try failure(await controller.load(careerID:UUID().uuidString.lowercased(),expectedAccountRevision:before.account.revision,origin:origin),"unknownCareer","rejectedBeforeAcceptance")
        // Original reservation, then original staged result, each provable without any automatic finish.
        for point in [LocalStoreFaultPoint.afterHeadReplace,.afterCandidateWrite] {
            before = try store.captureCurrent(); faults.point = point
            try check(unknown(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:before.account.revision,origin:origin)),"original pending uncertainty \(point)")
            let p = try store.pendingWork()!.command
            let summary = try value(await controller.inspect(origin:origin,library:true))
            try check(summary["pendingAction"]?["action"] == .string("saveLocalCareer") && summary["pendingAction"]?["canFinish"] == .bool(true),"exact original pending source recognized")
            try check(try store.captureCurrent().account.revision == p.reservedRevision,"free inspection no auto finish")
            try failure(await controller.load(careerID:id,expectedAccountRevision:p.reservedRevision,origin:origin),"pendingAction","rejectedBeforeAcceptance")
            if try store.stagedResult(for:p) == nil { try store.stage(record,for:p) }
            _ = try store.finish(p)
        }
        // Finish head published but witness update throws: original result reference+hash proves commit.
        before = try store.captureCurrent(); faults.point = .beforeWitnessUpdate; faults.remaining = 2
        try check(unknown(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:before.account.revision,origin:origin)),"original finish publication uncertain")
        _ = try value(await controller.inspect(origin:origin,library:true))
        try check(try store.captureCurrent().account.revision == before.account.revision+2 && store.captureCurrent().currentRecord == record,"exact committed result recognized")
        // Exact paid Load successor ledger row is recognized and remains one debit.
        before = try store.captureCurrent(); faults.point = .afterHeadReplace
        try check(unknown(await controller.load(careerID:id,expectedAccountRevision:before.account.revision,origin:origin)),"paid load publication uncertain")
        let paid = try value(await controller.inspect(origin:origin,library:true))
        try check(paid["credits"]?["balance"] == .integer(499) && paid["accountRevision"] == .integer(before.account.revision+1),"exact paid Load successor recognized")
        // Another writer advances after the uncertain original Load. A successful generic read is NOT proof.
        let foreign = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding), foreignOrigin = foreign.context.current()
        before = try store.captureCurrent(); faults.point = .afterHeadReplace
        try check(unknown(await foreign.load(careerID:id,expectedAccountRevision:before.account.revision,origin:foreignOrigin)),"second uncertain paid load")
        try rawSave()
        let foreignBytes = try Data(contentsOf:headURL), foreignRevision = try store.library().revision
        try failure(await foreign.inspect(origin:foreignOrigin,library:true),"recoveryFailed","recoveryUnavailable")
        try check(unknown(await foreign.load(careerID:id,expectedAccountRevision:foreignRevision,origin:foreignOrigin)),"foreign advancement cannot lift original uncertainty")
        try check(try Data(contentsOf:headURL) == foreignBytes,"refused unrelated head has zero extra debit/effect")
        // Original command witness likewise refuses a later, otherwise valid same-world save.
        let mutation = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding), mutationOrigin = mutation.context.current()
        before = try store.captureCurrent(); faults.point = .beforeWitnessUpdate; faults.remaining = 2
        try check(unknown(await mutation.perform(.saveCurrent,careerID:id,expectedAccountRevision:before.account.revision,origin:mutationOrigin)),"uncertain original command completion")
        _ = try store.captureCurrent(); try rawSave()
        try failure(await mutation.inspect(origin:mutationOrigin,library:true),"recoveryFailed","recoveryUnavailable")
        try check(unknown(await mutation.perform(.saveCurrent,careerID:id,expectedAccountRevision:store.library().revision,origin:mutationOrigin)),"foreign command head keeps mutation gate")
        // Negative-only storage fixture: actual 500 local ledger debits, never a playable/world result.
        let zeroClaims = Claims(), zeroID = UUID().uuidString.lowercased()
        let zeroStore = try LocalGameStore(root:root.appendingPathComponent("zero-negative"),accountKey:String(repeating:"0",count:64),claims:zeroClaims)
        _ = try zeroStore.openAccount()
        let storageOnly = try LocalCareerRecord(careerID:zeroID,name:"Storage negative only",world:LocalWorldState(state:.object(["human_club_key":.integer(0),"clubs":.array([.object(["name":.string("Storage only")])]),"calendar":.object(["season":.integer(1),"week":.integer(1)])])))
        let q = try zeroStore.reserve(action:.createCareer,careerID:zeroID,expectedRevision:1,input:.object([:]));try zeroStore.stage(storageOnly,for:q);_ = try zeroStore.finish(q)
        for _ in 0..<500 { _ = try zeroStore.loadCareer(zeroID,expectedRevision:zeroStore.library().revision) }
        let zero = LocalGameController(store:zeroStore,bundle:bundle,catalogue:catalogue,binding:binding)
        try failure(await zero.load(careerID:zeroID,expectedAccountRevision:zeroStore.library().revision,origin:zero.context.current()),"insufficientCredits","rejectedBeforeAcceptance")
        try check(try zeroStore.library().balance == 0 && zeroStore.library().pending == nil,"zero credit read rejection has no grant/pending")
    }
    static func classificationControls(bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-classification-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let claims = Claims(), key = String(repeating:"c",count:64)
        let store = try LocalGameStore(root:root,accountKey:key,claims:claims)
        let controller = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
        let cases:[(Error,String,String)] = [
            (LocalLineupValidator.Failure.malformedWorld,"corruptStore","readUnavailable"),
            (LocalLineupValidator.Failure.unsupportedFormation,"invalidSelection","rejectedBeforeAcceptance"),
            (LocalContractDecisions.Failure.invalidWorld,"corruptStore","readUnavailable"),
            (LocalContractDecisions.Failure.invalidTerms,"invalidTerms","rejectedBeforeAcceptance"),
            (LocalWeeklyEconomy.Failure.malformedWorld,"corruptStore","readUnavailable"),
            (LocalContractClock.Failure.malformedWorld,"corruptStore","readUnavailable"),
            (LocalStoreFailure.inaccessible,"protectedDataUnavailable","readUnavailable"),
            (LocalStoreFailure.claimUnavailable,"claimUnavailable","readUnavailable"),
            (LocalStoreFailure.corrupt,"corruptStore","readUnavailable"),
            (LocalStoreFailure.uninitialized,"uninitializedStore","readUnavailable"),
            (LocalStoreFailure.pendingCommand,"pendingAction","rejectedBeforeAcceptance"),
            (LocalStoreFailure.unknownCareer,"unknownCareer","rejectedBeforeAcceptance"),
            (LocalStoreFailure.insufficientCredits,"insufficientCredits","rejectedBeforeAcceptance"),
            (LocalStoreFailure.staleRevision,"staleRevision","rejectedBeforeAcceptance"),
            (LocalStoreFailure.unsupportedSize,"unsupportedSize","rejectedBeforeAcceptance")]
        for (error,code,disposition) in cases {
            if code == "corruptStore" { try check(controller.readCode(error) == "corruptStore","same malformed source category during read") }
            let envelope = controller.errorBeforeAcceptance(error).wireEnvelope
            try check(envelope["kind"] == .string(disposition == "readUnavailable" ? "unavailableRead" : "rejectedBeforeAcceptance") && envelope["error"]?["code"] == .string(code) && envelope["error"]?["disposition"] == .string(disposition),"typed zero-write classification \(code)")
        }
        try check(claims.value == nil,"pure classifier never claims/grants")
        try check(try FileManager.default.contentsOfDirectory(atPath:root.appendingPathComponent(key).path).isEmpty,"pure classifier performs no state writes")
    }
    static func setupControls(bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-setup-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try LocalGameStore(root:root,accountKey:String(repeating:"a",count:64),claims:Claims())
        _ = try store.openAccount()
        let library = try LocalSnapshotAssembler.library(store.captureCurrent(),origin:LocalOrigin(nativeAccountEpoch:"setup-test-native",viewEpoch:"setup-test-view"),bundle:bundle,catalogue:catalogue,binding:binding)
        let options = library["setup"]!["clubOptions"]!.array!, countries = library["setup"]!["countryOptions"]!.array!
        let clubs = options.filter{$0["kind"] == .string("club")}
        let sources = GameDataBundle.divisionOrder.flatMap{bundle.value["clubs"]![$0]!.array!}
        try check(clubs.count == 80 && sources.count == 80,"real playable catalogue80")
        var totals:[String:Int] = [:]
        for (index,club) in clubs.enumerated() {
            let source = sources[index].string!, name = bundle.value["club_metadata"]![source]!["country"]!.string!
            let country = countries.filter{$0["optionID"] == club["countryOptionID"]}
            try check(country.count == 1 && country[0]["playable"] == .bool(true) && country[0]["label"] == .string(name),"native existing club country association \(index)")
            totals[name,default:0] += 1
        }
        try check(totals == ["England":64,"Europe":16],"actual pinned country distribution")
        try check(options.filter{$0["kind"] == .string("customName")}.allSatisfy{$0["countryOptionID"] == .null},"custom name remains explicitly country-independent")
    }
    static func nextValidationControls(bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding,repo:URL) async throws {
        print("STEP old schema1 record-only compatibility"); fflush(stdout)
        guard let oldPath = ProcessInfo.processInfo.environment["GAFFER_LOCAL_OLD_RECORDS"] else { throw TestFailure(message:"explicit workspace record-only fixture directory required") }
        let oldRoot = URL(fileURLWithPath:oldPath), fixtures:[(String,String,LocalCareerContinuation)] = [
            ("liverpool-office.record.json","061baf7b53b47270806cae31f3ef7598e7600d56727e6efc63efb3921caf7a0e",.office),
            ("sunderland-match-presentation.record.json","a81c262166793d073661cb018efc990c8a95fdc1301e0094f3df5604b509930c",.matchPresentation)]
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-next-compat-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let claims=Claims(),store=try LocalGameStore(root:root,accountKey:String(repeating:"a",count:64),claims:claims)
        _ = try store.openAccount()
        var imported:[LocalCareerRecord]=[]
        for (file,sha,phase) in fixtures {
            let bytes=try Data(contentsOf:oldRoot.appendingPathComponent(file));try check(GameDataBundle.hash(bytes) == sha,"actual old record-only bytes \(file)")
            let record=try LocalCareerRecord(json:LocalJSONValue.decode(bytes))
            try check(record.continuation == phase && (phase == .office ? record.weekly != nil : record.weekly == nil),"actual old continuation, not inferred UI phase")
            try LocalContinuationRules.validate(record);count += 1
            try guardControls(record)
            // Test-only import of hash-fenced copied records, never a production import API or live profile.
            let prepared=try store.preflight(capture:store.captureCurrent(),action:.createCareer,careerID:record.careerID,input:.object(["testOnlyOldRecordSHA":.string(sha)]),result:record)
            _ = try store.reservePrepared(prepared,authorize:{});try store.stagePrepared(prepared,authorize:{});_ = try store.finish(prepared.command)
            let before=try store.captureCurrent(),anchor=claims.value
            let controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
            let origin=controller.context.current()
            let snapshot=try value(await controller.inspect(origin:origin))
            try check(snapshot["capabilities"]?.object?.count == 15,"old schema1 assembled R4 capability15")
            try check(snapshot["continuation"] == .string(phase.rawValue),"healthy old phase retained")
            try check(try store.captureCurrent().sameHead(as:before) && claims.value == anchor && store.resumeCurrent() == record,"new binding free inspection no migration/write/claim/record change")
            imported.append(record)
        }
        let current=try store.captureCurrent();try check(current.account.careers.count == 2 && current.currentRecord == imported[1],"two old careers; free current is Sunderland only")
        let controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding),origin=controller.context.current()
        let library=try value(await controller.inspect(origin:origin,library:true))
        try check(library["careers"]?.array?.count == 2 && library["currentCareerID"] == .string(imported[1].careerID),"coherent Library preserves both native handles/current")
        let oldBinding=try LocalRuleBinding(ruleManifestSHA256:String(repeating:"c",count:64))
        let oldPending=try store.reserve(action:.saveCareer,careerID:imported[1].careerID,expectedRevision:current.account.revision,input:.object(["compatibility":oldBinding.json,"parameters":.object([:])]))
        let reserved=try store.captureCurrent();let pendingValue=try value(await controller.inspect(origin:origin))
        try check(pendingValue["pendingAction"]?["compatibility"] == .string("incompatible") && pendingValue["pendingAction"]?["canFinish"] == .bool(false),"old pending source binding stays incompatible")
        if case .recoveryUnavailable("incompatibleRecovery") = await controller.finishPending(expectedAccountRevision:oldPending.reservedRevision,origin:origin) {count += 1} else {throw TestFailure(message:"old pending silently restamped")}
        try check(try store.captureCurrent().sameHead(as:reserved),"incompatible recovery never writes")
        print("STEP captured n1...4 phase validation");fflush(stdout)
        let oracle=ProcessInfo.processInfo.environment["GAFFER_NEXT_FRIENDLY_ORACLE"] ?? repo.appendingPathComponent("app/apple/LocalNextFriendly012/next-friendly-oracle.json").path
        for slot in 0..<4 {
            let row=try selected(oracle,hash:"a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1") { root in
                let cases=root["cases"] as! [[String:Any]],rounds=cases[0]["rounds"] as! [[String:Any]];return rounds[slot]
            }
            if slot == 0 {
                for bad:LocalJSONValue in [.array([.object([:])]),.string("unexpected"),.integer(1),.bool(false),.null] {
                    var changed=row["selection"]!.object!;changed["individual_tactics"] = bad
                    try throwsError {_ = try sourceSelectionForNext(.object(changed))}
                }
                var absent=row["selection"]!.object!;absent.removeValue(forKey:"individual_tactics")
                _ = try sourceSelectionForNext(.object(absent));count += 1
            }
            let picked=try LocalGameAction.selection(LocalGameAction.selectionJSON(try sourceSelectionForNext(row["selection"]!)))
            let selected=try LocalGameAction.selectionJSON(picked),report=row["expected_public"]!,compact=row["expected_compact"]!
            for phase in [LocalCareerContinuation.matchPresentation,.weeklyDue] {
                let record=try LocalCareerRecord(careerID:imported[0].careerID,name:"Actual captured phase",world:LocalWorldState(state:row["expected_post_match_world"]!),selection:selected,report:report,compact:compact,weekly:nil,continuation:phase)
                try LocalContinuationRules.validate(record);count += 1
                let invalid=try LocalCareerRecord(careerID:record.careerID,name:record.name,world:record.world,selection:selected,report:report,compact:compact,weekly:row["weekly"]!["expected_return"]!,continuation:phase)
                try throwsError {try LocalContinuationRules.validate(invalid)}
            }
            for phase in [LocalCareerContinuation.weeklyPresentation,.requiredChoices] {
                let record=try LocalCareerRecord(careerID:imported[0].careerID,name:"Actual captured weekly phase",world:LocalWorldState(state:row["weekly"]!["expected_world"]!),selection:selected,report:report,compact:compact,weekly:row["weekly"]!["expected_return"]!,continuation:phase)
                try LocalContinuationRules.validate(record);count += 1
            }
            let office=try LocalCareerRecord(careerID:imported[0].careerID,name:"Actual captured acknowledged choices",world:LocalWorldState(state:row["choices"]!["expected_world"]!),selection:selected,report:report,compact:compact,weekly:row["weekly"]!["expected_return"]!,continuation:.office)
            try LocalContinuationRules.validate(office);count += 1
            if slot<3 {
                let action=LocalGameAction.playNext(fixtureIndex:slot-3,selection:picked,mode:.full),params=try action.parameters(seed:nil,offerKeys:[])
                try check(Set(params.object!.keys) == ["fixtureIndex","selection","mode"],"exact canonical next parameters")
                let decoded=try LocalGameAction.decode(.playNextFriendly,params)
                try check(decoded.parameters(seed:nil,offerKeys:[]) == params,"new raw action roundtrip")
            }
            print("PASS captured phase count \(slot+1)");fflush(stdout)
        }
    }
    static func sourceSelectionForNext(_ value:LocalJSONValue) throws -> LocalMatchSelection {
        guard var d=value.object else {throw TestFailure(message:"source selection must be an object")}
        if let tactics=value["individual_tactics"] {
            if tactics == .array([]) {d["individual_tactics"] = .object([:])}
            else {guard tactics.object != nil else {throw TestFailure(message:"unexpected source individual tactics representation")}}
        } else {d["individual_tactics"] = .object([:])}
        d["planned_substitutions"] = value["planned_substitutions"] ?? .array([])
        return try LocalGameAction.selection(.object(d))
    }
    static func sourceAdapterControls(_ selected:LocalJSONValue) throws {
        let expected=try sourceSelectionForNext(selected)
        for representation:LocalJSONValue? in [nil,.array([]),.object([:])] {
            var v=selected.object!;v["individual_tactics"] = representation
            let adapted=try sourceSelectionForNext(.object(v))
            try check(adapted.starting == expected.starting && adapted.bench == expected.bench,"bounded actual empty representation adaptation")
        }
        for bad:LocalJSONValue in [.array([.object([:])]),.string("unexpected"),.integer(1),.bool(false),.null] {
            var v=selected.object!;v["individual_tactics"] = bad
            try throwsError {_ = try sourceSelectionForNext(.object(v))}
        }
    }
    static func nextFlowControls(args:[String],bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) async throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("local-next-flow-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let claims=Claims(),faults=Faults(),store=try LocalGameStore(root:root,accountKey:String(repeating:"e",count:64),claims:claims,fault:{try faults.call($0)})
        var controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding,seed:{0}),origin=controller.context.current()
        _ = try value(await controller.open(origin:origin),stage:"empty-library-and-setup")
        let created=try value(await controller.perform(.create(name:"Local Next QA",club:"My Club",country:"England"),careerID:nil,expectedAccountRevision:1,origin:origin),stage:"created-career")
        let id=created["career"]!["id"]!.string!
        _ = try value(await controller.inspect(origin:origin,library:true),stage:"healthy-current-library")
        try check(created["capabilities"]?.object?.count == 15 && created["capabilities"]?["playNextFriendly"] == .bool(false),"actual R4 create caps")
        _ = try value(await controller.perform(.reviewOffers,careerID:id,expectedAccountRevision:try store.captureCurrent().account.revision,origin:origin),stage:"opening-offers-kept-open")
        var recoverySource:LocalCareerRecord?,recoverySelection:LocalMatchSelection?
        for n in 1...4 {
            print("STEP actual controller friendly \(n)");fflush(stdout)
            let source=try store.captureCurrent(),record=source.currentRecord!,world=record.world.state
            let human=Int(world["human_club_key"]!.integer!),formation=world["clubs"]!.array![human]["default_formation"]!.string!
            if n>1 {
                _ = try value(await controller.inspect(origin:origin,library:true),stage:"next-\(n)-ready-current-library")
                let ready=try value(await controller.inspect(origin:origin),stage:"next-\(n)-ready-office")
                try check(ready["capabilities"]?["playNextFriendly"] == .bool(true) && ready["capabilities"]?["playFirstFriendly"] == .bool(false),"native next capability from actual ready phase")
            }
            let advice=try value(await controller.teamAdvice(careerID:id,expectedAccountRevision:source.account.revision,formation:formation,origin:origin),stage:n == 1 ? "native-team-advice" : "next-\(n)-native-team-advice")
            let selection=try LocalGameAction.selection(advice["selection"]!)
            if n == 1 {try sourceAdapterControls(advice["selection"]!)}
            let index=n-5,action:LocalGameAction = n == 1 ? .play(selection:selection,mode:.full) : .playNext(fixtureIndex:index,selection:selection,mode:.full)
            if n>1 {
                try check(rejected(await controller.perform(.play(selection:selection,mode:.full),careerID:id,expectedAccountRevision:source.account.revision,origin:origin)),"first action remains first-only")
                let wrong=index == -1 ? -2 : index+1
                try check(rejected(await controller.perform(.playNext(fixtureIndex:wrong,selection:selection,mode:.full),careerID:id,expectedAccountRevision:source.account.revision,origin:origin)),"out-of-order source index before reserve")
                try check(try store.captureCurrent().sameHead(as:source),"invalid next preserves source/head/ledger")
            }
            if n == 2 {recoverySource=record;recoverySelection=selection}
            let played=try value(await controller.perform(action,careerID:id,expectedAccountRevision:source.account.revision,origin:origin),stage:n == 1 ? "full-first-friendly-presentation" : "next-\(n)-full-friendly-presentation")
            let matched=try store.captureCurrent(),latest=matched.currentRecord!,now=latest.world.state
            try check(latest.weekly == nil && latest.continuation == .matchPresentation && played["weekly"] == .null,"new match explicitly clears previous weekly")
            try check(played["presentation"]?["report"]?["fixture_index"] == .integer(Int64(index)) && played["presentation"]?["report"]?["competition_round"] == .integer(Int64(n)),"actual reported bounded index/round")
            try check(played["presentation"]?["report"]?["competition"] == .string("Pre-season friendly"),"actual source friendly competition")
            try check((latest.report?["frames"]?.array?.count ?? 0)>100 && latest.compact?["frames"] == nil,"genuine full replay and private compact")
            try check(latest.compact?["live_management"]?["side"] == .string(n%2 == 1 ? "home" : "away"),"second/fourth human away")
            try check(Array(now["calendar"]!["friendly_results"]!.array!.prefix(n-1)) == world["calendar"]!["friendly_results"]!.array!,"all prior results retained")
            try check(Array(now["calendar"]!["friendly_match_reports"]!.array!.prefix(n-1)) == (world["calendar"]!["friendly_match_reports"]?.array ?? []),"all prior report/action identities retained")
            try check(rejected(await controller.perform(action,careerID:id,expectedAccountRevision:matched.account.revision,origin:origin)),"duplicate match cannot reroll")
            let weekly=try value(await controller.perform(.weekly,careerID:id,expectedAccountRevision:matched.account.revision,origin:origin),stage:n == 1 ? "weekly-accounts-presentation" : "next-\(n)-weekly-accounts-presentation")
            try check(weekly["weekly"]?["market_tick"] == .integer(Int64(n)) && weekly["continuation"] == .string("weeklyPresentation"),"separate financial interval once")
            var state=try store.captureCurrent()
            try check(rejected(await controller.perform(.weekly,careerID:id,expectedAccountRevision:state.account.revision,origin:origin)),"no duplicate weekly")
            if n<4 {try check(rejected(await controller.perform(.playNext(fixtureIndex:index+1,selection:selection,mode:.full),careerID:id,expectedAccountRevision:state.account.revision,origin:origin)),"cannot skip explicit weekly acknowledgement")}
            _ = try value(await controller.perform(.acknowledgeWeekly,careerID:id,expectedAccountRevision:state.account.revision,origin:origin),stage:n == 1 ? "weekly-ack-required-choices" : "next-\(n)-weekly-ack-required-choices")
            var choices=0
            while try LocalContinuationRules.requiresChoices(store.captureCurrent().currentRecord!.world) {
                state=try store.captureCurrent();let w=state.currentRecord!.world,action:LocalGameAction
                if let key=try LocalSnapshotAssembler.expiredAdultKeys(w).first {action = .releasePlayer(Int(key))}
                else if let trial=w.state["living"]?["youth"]?["trialists"]?.array?.first(where:{$0["review_pending"] == .bool(true)}) {
                    let key=trial["trialist_key"]!.string!;action=(trial["trial_matches_remaining"]!.integer!>0) ? .retainTrialist(key) : .releaseTrialist(key)
                } else {action = .reviewOffers}
                choices += 1;guard choices<=30 else {throw TestFailure(message:"actual choices did not converge")}
                _ = try value(await controller.perform(action,careerID:id,expectedAccountRevision:state.account.revision,origin:origin),stage:n == 1 ? "generated-required-choice-\(choices)" : "next-\(n)-required-choice-\(choices)")
            }
            state=try store.captureCurrent();try check(state.currentRecord!.continuation == .office,"explicit choices reach Office")
            if n == 1 {
                let preserved=state.currentRecord!,revision=state.account.revision
                controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding);origin=controller.context.current()
                _ = try value(await controller.inspect(origin:origin,library:true),stage:"office-restart-current-library")
                _ = try value(await controller.inspect(origin:origin),stage:"office-free-restart")
                try check(try store.captureCurrent().account.revision == revision && store.resumeCurrent() == preserved,"normal controller restart free/unchanged")
                _ = try value(await controller.inspect(origin:origin,library:true),stage:"paid-load-origin-current-library")
                faults.point = .afterHeadReplace
                try check(unknown(await controller.load(careerID:id,expectedAccountRevision:revision,origin:origin),stage:"actual-uncertain-paid-load"),"actual uncertain Load reply")
                _ = try value(await controller.inspect(origin:origin),stage:"post-load-free-reconciliation")
            }
            if n == 4 {
                let done=try store.captureCurrent(),record=done.currentRecord!
                _ = try value(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:done.account.revision,origin:origin),stage:"all-four-current-save")
                let saved=try store.captureCurrent();controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding);origin=controller.context.current()
                _ = try value(await controller.inspect(origin:origin,library:true),stage:"all-four-restart-current-library")
                let resumed=try value(await controller.inspect(origin:origin),stage:"all-four-free-restart")
                try check(try store.captureCurrent().sameHead(as:saved) && store.resumeCurrent() == record,"all-four restart preserves source world/report/weekly/continuation")
                try check(resumed["capabilities"]?["playNextFriendly"] == .bool(false) && resumed["capabilities"]?["playFirstFriendly"] == .bool(false),"fourth closes both match actions; no league activation")
                try check(rejected(await controller.perform(.playNext(fixtureIndex:-1,selection:selection,mode:.full),careerID:id,expectedAccountRevision:saved.account.revision,origin:origin)),"no fifth/reroll")
            }
            let settled=try store.captureCurrent();try check(settled.account.balance == 499 && settled.account.ledger.count == 2,"global test wallet499/one grant/one explicit load")
            try writeCapture(args,part:"round\(n)");captured.removeAll(keepingCapacity:false)
            print("PASS actual controller friendly \(n), weekly/ack/\(choices) explicit choices; capture flushed");fflush(stdout)
        }
        try await nextPendingControls(args:args,source:recoverySource!,selection:recoverySelection!,bundle:bundle,catalogue:catalogue,binding:binding)
        print("PASS NativeNextFriendly012 actual controller flow \(count) checks; no installed app/provider acceptance")
    }
    static func nextPendingControls(args:[String],source:LocalCareerRecord,selection:LocalMatchSelection,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) async throws {
        print("STEP actual new-action original-input recovery on separate native-computed controlled copy");fflush(stdout)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("local-next-pending-"+UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:root)}
        let claims=Claims(),faults=Faults(),store=try LocalGameStore(root:root,accountKey:String(repeating:"f",count:64),claims:claims,fault:{try faults.call($0)})
        _ = try store.openAccount()
        // Test-only seed from the just-computed native Office record; no supplied result is passed to playNext.
        let setup=try store.preflight(capture:store.captureCurrent(),action:.createCareer,careerID:source.careerID,input:.object(["testOnlyNativeControlledCopy":.bool(true)]),result:source)
        _ = try store.reservePrepared(setup,authorize:{});try store.stagePrepared(setup,authorize:{});_ = try store.finish(setup.command)
        let controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding),origin=controller.context.current()
        _ = try value(await controller.inspect(origin:origin,library:true),stage:"pending-next-copy-current-library")
        _ = try value(await controller.inspect(origin:origin),stage:"pending-next-copy-ready-office")
        let before=try store.captureCurrent()
        faults.point = .afterCandidateWrite
        let action=LocalGameAction.playNext(fixtureIndex:-3,selection:selection,mode:.full)
        try check(unknown(await controller.perform(action,careerID:source.careerID,expectedAccountRevision:before.account.revision,origin:origin),stage:"next-2-actual-staged-outcome-unknown"),"actual new-action stage ambiguity")
        let pending=try store.captureCurrent(),command=pending.account.pending!
        try check(command.action == .playNextFriendly && command.input["parameters"]?["fixtureIndex"] == .integer(-3),"original new action/index persisted")
        try check(command.input["parameters"]?["selection"] == LocalGameAction.selectionJSON(selection),"original selection retained without caller rekey")
        let library=try value(await controller.inspect(origin:origin),stage:"next-2-original-pending-library")
        try check(library["pendingAction"]?["action"] == .string("playLocalNextFriendly") && library["pendingAction"]?["canFinish"] == .bool(true),"sanitized new action pending literal")
        try check(try store.captureCurrent().sameHead(as:pending),"free pending inspection never auto finishes")
        let incompatible=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:try LocalRuleBinding(ruleManifestSHA256:String(repeating:"c",count:64)))
        if case .recoveryUnavailable("incompatibleRecovery") = await incompatible.finishPending(expectedAccountRevision:pending.account.revision,origin:incompatible.context.current()) {count += 1} else {throw TestFailure(message:"new pending binding restamped")}
        try check(try store.captureCurrent().sameHead(as:pending),"incompatible new pending remains exact")
        let recovered=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding),newOrigin=recovered.context.current()
        _ = try value(await recovered.inspect(origin:newOrigin,library:true),stage:"next-2-restart-original-pending-library")
        _ = try value(await recovered.finishPending(expectedAccountRevision:pending.account.revision,origin:newOrigin),stage:"next-2-original-pending-recovered-full-report")
        try check(try store.captureCurrent().currentRecord == pending.stagedRecord && store.pendingWork() == nil,"original staged next result recovered exactly")
        try check(try store.captureCurrent().account.balance == 500 && store.captureCurrent().account.ledger.count == 1,"separate recovery control never charges or regrants")
        try writeCapture(args,part:"pending-next");captured.removeAll(keepingCapacity:false)
    }
    static func nextFenceControls(args:[String],bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) async throws {
        print("STEP new-action stale ownership/revision/origin/lease/source-ABA controls");fflush(stdout)
        let repo=URL(fileURLWithPath:args[5]),oracle=ProcessInfo.processInfo.environment["GAFFER_NEXT_FRIENDLY_ORACLE"] ?? repo.appendingPathComponent("app/apple/LocalNextFriendly012/next-friendly-oracle.json").path
        let row=try selected(oracle,hash:"a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1") { root in
            let cases=root["cases"] as! [[String:Any]],rounds=cases[0]["rounds"] as! [[String:Any]];return rounds[2]
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("local-next-fences-"+UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:root)}
        let claims=Claims(),store=try LocalGameStore(root:root,accountKey:String(repeating:"d",count:64),claims:claims)
        _ = try store.openAccount()
        let id=UUID().uuidString.lowercased(),record=try LocalCareerRecord(careerID:id,name:"Source-backed new-action fence control",world:LocalWorldState(state:row["choices"]!["expected_world"]!),selection:LocalGameAction.selectionJSON(sourceSelectionForNext(row["selection"]!)),report:row["expected_public"],compact:row["expected_compact"],weekly:row["weekly"]!["expected_return"],continuation:.office)
        try LocalContinuationRules.validate(record);count += 1
        let otherID=UUID().uuidString.lowercased(),other=try LocalCareerRecord(careerID:otherID,name:"Owned noncurrent fence control",world:record.world,selection:record.selection,report:record.report,compact:record.compact,weekly:record.weekly,continuation:record.continuation)
        let otherPrepared=try store.preflight(capture:store.captureCurrent(),action:.createCareer,careerID:otherID,input:.object(["testOnlyOwnedOther":.bool(true)]),result:other)
        _ = try store.reservePrepared(otherPrepared,authorize:{});try store.stagePrepared(otherPrepared,authorize:{});_ = try store.finish(otherPrepared.command)
        let seed=try store.preflight(capture:store.captureCurrent(),action:.createCareer,careerID:id,input:.object(["testOnlySourceContext":.bool(true)]),result:record)
        _ = try store.reservePrepared(seed,authorize:{});try store.stagePrepared(seed,authorize:{});_ = try store.finish(seed.command)
        let controller=LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding),origin=controller.context.current(),before=try store.captureCurrent(),anchor=claims.value
        var world=record.world
        let human=Int(world.state["human_club_key"]!.integer!)
        let selection=try sourceSelectionForNext(LocalSeasonSelection.selection(world:&world,clubKey:human))
        let action=LocalGameAction.playNext(fixtureIndex:-1,selection:selection,mode:.full)
        for wrong in [LocalOrigin(nativeAccountEpoch:"stale-native",viewEpoch:origin.viewEpoch),LocalOrigin(nativeAccountEpoch:origin.nativeAccountEpoch,viewEpoch:"stale-view")] {
            if case .staleContext = await controller.perform(action,careerID:id,expectedAccountRevision:before.account.revision,origin:wrong) {count += 1} else {throw TestFailure(message:"new action accepted stale originating context")}
            try check(try store.captureCurrent().sameHead(as:before) && claims.value == anchor,"stale origin leaves exact head/claim")
        }
        if case .rejectedBeforeAcceptance("staleRevision") = await controller.perform(action,careerID:id,expectedAccountRevision:before.account.revision-1,origin:origin) {count += 1} else {throw TestFailure(message:"new action accepted stale revision")}
        try check(before.account.careers.count == 2,"actual owned-other career exists for membership negative")
        try check(rejected(await controller.perform(action,careerID:otherID,expectedAccountRevision:before.account.revision,origin:origin)),"new action rejects owned noncurrent handle without Load")
        try check(rejected(await controller.perform(action,careerID:UUID().uuidString.lowercased(),expectedAccountRevision:before.account.revision,origin:origin)),"new action rejects unknown handle")
        try check(try store.captureCurrent().sameHead(as:before) && claims.value == anchor,"revision/ownership failures exact head/claim unchanged")
        // Native-computed fourth result: measure real maximum-friendly admission widths, never an expected result replay.
        let parameters=try action.parameters(seed:nil,offerKeys:[])
        let computed=try LocalContinuationRules.compute(action:action,source:record,careerID:id,parameters:parameters,factory:LocalWorldFactory(bundle:bundle),catalogue:catalogue)
        let input=LocalJSONValue.object(["compatibility":binding.json,"parameters":parameters])
        let prepared=try store.preflight(capture:before,action:.playNextFriendly,careerID:id,input:input,result:computed)
        // Admission requires an active command; reproduce the original harness setup error explicitly.
        try throwsError {_ = try controller.context.admit(origin,steps:["reserve"])}
        try controller.context.begin(origin)
        let current=controller.context.replaceView()
        try throwsError {_ = try controller.context.admit(origin,steps:["reserve"])}
        controller.context.end()
        try check(try store.captureCurrent().sameHead(as:before) && claims.value == anchor,"new action invalidation before admission leaves exact head/claim")
        // An issued finite lease may finish after invalidation, only in its original one-use order.
        let authority=LocalContextAuthority(),leaseOrigin=authority.current()
        try authority.begin(leaseOrigin)
        let lease=try authority.admit(leaseOrigin,steps:["reserve","stage","finish"])
        authority.invalidate()
        try throwsError {try lease.consume("stage")}
        try lease.consume("reserve");try lease.consume("stage");try lease.consume("finish")
        try throwsError {try lease.consume("finish")}
        authority.end()
        try check(try store.captureCurrent().sameHead(as:before) && claims.value == anchor,"finite lease ordering controls perform no Store writes")
        _ = try value(await controller.perform(.saveCurrent,careerID:id,expectedAccountRevision:before.account.revision,origin:current))
        let advanced=try store.captureCurrent(),advancedClaim=claims.value
        try check(advanced.currentRecord == record && advanced.account.revision>before.account.revision,"source world bytes identical after genuine head advance")
        try throwsError {_ = try store.reservePrepared(prepared,authorize:{})}
        try check(try store.captureCurrent().sameHead(as:advanced) && claims.value == advancedClaim,"new action rejects same-world ABA by exact captured head/revision")
        let measured=try store.preflight(capture:advanced,action:.playNextFriendly,careerID:id,input:input,result:computed)
        _ = try store.reservePrepared(measured,authorize:{});try store.stagePrepared(measured,authorize:{})
        let accountRoot=root.appendingPathComponent(String(repeating:"d",count:64)),candidateBytes=try Data(contentsOf:accountRoot.appendingPathComponent(measured.command.candidateKey+".json")).count
        let reservedHeadBytes=try Data(contentsOf:accountRoot.appendingPathComponent("account.json")).count,pendingBytes=try measured.command.json.encoded().count
        _ = try store.finish(measured.command)
        let finished=try store.captureCurrent(),finishedClaim=claims.value,completionHeadBytes=try Data(contentsOf:accountRoot.appendingPathComponent("account.json")).count
        try check(finished.currentRecord==computed && finished.account.balance==500 && finished.account.ledger.count==1,"actual fourth candidate/preflight/finish with no debit")
        print("MEASURE native fourth world=\(try computed.world.state.encoded().count) report=\(try computed.report!.encoded().count) compact=\(try computed.compact!.encoded().count) candidate=\(candidateBytes) pending=\(pendingBytes) reservedHead=\(reservedHeadBytes) completionHead=\(completionHeadBytes)");fflush(stdout)
        controller.context.invalidate()
        if case .staleContext = await controller.perform(action,careerID:id,expectedAccountRevision:finished.account.revision,origin:current) {count += 1} else {throw TestFailure(message:"new action accepted revoked native document authority")}
        try check(try store.captureCurrent().sameHead(as:finished) && claims.value == finishedClaim,"native document revocation leaves exact head/claim")
        print("PASS NativeNextFriendly012 new-action fence \(count) checks; native-computed fourth admission widths; no installed app or public fixture capture")
    }
    static func main() async throws {
        let args = CommandLine.arguments
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1])), catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        if args.contains("--next-fences-only") {
            try await nextFenceControls(args:args,bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)))
            return
        }
        if args.contains("--next-flow") {
            try await nextFlowControls(args:args,bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)))
            return
        }
        if args.contains("--next-validation-only") {
            try freshGuardControls(bundle)
            try await nextValidationControls(bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)),repo:URL(fileURLWithPath:args[5]))
            print("PASS LocalNextFriendly012 validation/old-record \(count) checks");return
        }
        if args.contains("--mapping-setup-only") {
            let binding = try LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64))
            try classificationControls(bundle:bundle,catalogue:catalogue,binding:binding)
            try setupControls(bundle:bundle,catalogue:catalogue,binding:binding)
            print("PASS LocalController010 source mapping/setup \(count) checks"); return
        }
        if args.contains("--classification-only") {
            try classificationControls(bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)))
            print("PASS LocalController010 typed classification \(count) checks"); return
        }
        if args.contains("--conformance-only") {
            try await conformanceControls(bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)))
            print("PASS LocalController010 C2/F1 conformance \(count) checks");return
        }
        try freshGuardControls(bundle)
        if args.contains("--choice-only") || args.contains("--validation-only") || args.contains("--domain-error-only") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-controller-choice-"+UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:root) }
            try await actualExpiredChoice(root:root,bundle:bundle,catalogue:catalogue,binding:LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)),choicePath:args[3],aftermathPath:args[4],validateOnly:args.contains("--validation-only"),domainOnly:args.contains("--domain-error-only"))
            try writeCapture(args)
            print("PASS LocalController010 actual-source focused \(count) checks"); return
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-controller-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let deniedClaims = Claims()
        let deniedStore = try LocalGameStore(root:root.appendingPathComponent("denied"),accountKey:String(repeating:"e",count:64),claims:deniedClaims)
        try throwsError { _ = try deniedStore.openAccount(authorize:{throw LocalControllerFailure.staleContext}) }
        try check(deniedClaims.value == nil,"actual open/grant admission hook denies before claim")
        let claims = Claims(), faults = Faults(), key = String(repeating:"a",count:64)
        let store = try LocalGameStore(root:root,accountKey:key,claims:claims,fault:{try faults.call($0)})
        let binding = try LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64))
        var seeds = 0
        let controller = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding,seed:{seeds += 1; return 0})
        let origin = controller.context.current()
        let opened = try value(await controller.open(origin:origin),stage:"empty-library-and-setup")
        try check(opened["credits"]?["balance"] == .integer(500),"grant500")
        try check(opened["careers"] == .array([]),"empty real library")
        print("STEP create"); fflush(stdout); let created = try value(await controller.perform(.create(name:"Local",club:"My Club",country:"England"),careerID:nil,expectedAccountRevision:1,origin:origin),stage:"created-career")
        _ = try value(await controller.inspect(origin:origin,library:true),stage:"healthy-current-library")
        let id = created["career"]!["id"]!.string!, revision = created["accountRevision"]!.integer!
        try check(revision == 3 && seeds == 1,"create two transitions/free")
        try check(created["career"]?["last_saved_at"] == .null && created["career"]?["manual_saves"] == nil,"honest save metadata")
        try check(created["football"]?["club"]?["name"] != nil && created["football"]?["divisions"]?.array != nil && created["football"]?["fixtures"]?.array != nil,"three explicit envelopes")
        try check(created["football"]?["squad"]?.object != nil,"squad shape preserved")
        let beforeReview = try store.captureCurrent()
        var beforeReviewWorld = beforeReview.currentRecord!.world
        let humanBefore = Int(beforeReviewWorld.state["human_club_key"]!.integer!)
        var legalSelection = try LocalSeasonSelection.selection(world:&beforeReviewWorld,clubKey:humanBefore).object!
        legalSelection["individual_tactics"] = .object([:]); legalSelection["planned_substitutions"] = .array([])
        let legal = try LocalGameAction.selection(.object(legalSelection))
        if case .rejectedBeforeAcceptance("unsupportedProgression") = await controller.perform(.play(selection:legal,mode:.full),careerID:id,expectedAccountRevision:beforeReview.account.revision,origin:origin) { count += 1 }
        else { throw TestFailure(message:"legal XI must reach actual opening inbox gate") }
        try check(try store.captureCurrent().account.revision == beforeReview.account.revision && store.pendingWork() == nil,"inbox rejection no reserve")
        _ = try value(await controller.perform(.reviewOffers,careerID:id,expectedAccountRevision:beforeReview.account.revision,origin:origin),stage:"opening-offers-kept-open")
        let original = try store.captureCurrent(), originalWorld = original.currentRecord!.world
        try check(Set(opened.object!.keys).count == 11 && Set(created.object!.keys).count == 17,"joint flat reply key counts")
        try check(opened["capabilities"]?.object?.count == 7 && created["capabilities"]?.object?.count == 15,"joint exact capability sets")
        let beforeThrow = original.account.revision
        try check(rejected(await controller.perform(.renew(playerKey:0,wage:0,years:0,fee:0),careerID:id,expectedAccountRevision:original.account.revision,origin:origin)),"domain throw before reserve")
        try check(try store.captureCurrent().account.revision == beforeThrow && store.pendingWork() == nil,"no stranded pending")
        var selectionWorld = originalWorld
        let human = Int(originalWorld.state["human_club_key"]!.integer!)
        let selectionValue = try LocalSeasonSelection.selection(world:&selectionWorld,clubKey:human)
        var selected = selectionValue.object!; selected["individual_tactics"] = .object([:]); selected["planned_substitutions"] = .array([])
        let selection = try LocalGameAction.selection(.object(selected))
        var unsupported = selected; var tactics = unsupported["tactics"]!.object!; tactics["aggression"] = .string("get-stuck-in"); unsupported["tactics"] = .object(tactics)
        try throwsError { _ = try LocalGameAction.selection(.object(unsupported)) }
        let advice = try value(await controller.teamAdvice(careerID:id,expectedAccountRevision:original.account.revision,formation:selection.formation,origin:origin),stage:"native-team-advice")
        try check(advice["selection"] == .object(selected),"actual selector advice")
        try check(rejected(await controller.teamAdvice(careerID:id,expectedAccountRevision:original.account.revision,formation:"5-4-1",origin:origin)),"different requested advice formation is not ignored")
        let invalid = LocalMatchSelection(starting:selection.starting,bench:[selection.starting[0]],formation:selection.formation,tactics:selection.tactics)
        try throwsError { _ = try LocalGameAction.selectionJSON(invalid) }
        print("STEP play"); fflush(stdout); let played = try value(await controller.perform(.play(selection:selection,mode:.full),careerID:id,expectedAccountRevision:original.account.revision,origin:origin),stage:"full-first-friendly-presentation")
        try check(played["continuation"] == .string("matchPresentation"),"real match persisted")
        try check((played["presentation"]?["report"]?["frames"]?.array?.count ?? 0) > 100,"real full frames")
        let matched = try store.captureCurrent()
        try check(matched.currentRecord!.world.state["calendar"]?["tick"] == .integer(1),"actual aftermath")
        try check(rejected(await controller.perform(.play(selection:selection,mode:.full),careerID:id,expectedAccountRevision:matched.account.revision,origin:origin)),"no match reroll")
        print("STEP weekly"); fflush(stdout); let accounts = try value(await controller.perform(.weekly,careerID:id,expectedAccountRevision:matched.account.revision,origin:origin),stage:"weekly-accounts-presentation")
        try check(accounts["weekly"]?["market_tick"] == .integer(1),"real weekly")
        try check(accounts["continuation"] == .string("weeklyPresentation"),"explicit weekly acknowledgement needed")
        let week = try store.captureCurrent()
        try check(rejected(await controller.perform(.weekly,careerID:id,expectedAccountRevision:week.account.revision,origin:origin)),"no second financial tick")
        _ = try value(await controller.perform(.acknowledgeWeekly,careerID:id,expectedAccountRevision:week.account.revision,origin:origin),stage:"weekly-ack-required-choices")
        // Ordinary factory contracts do not expire at tick1. Do not alter them to manufacture a target.
        var state = try store.captureCurrent()
        try check(try LocalSnapshotAssembler.expiredAdultKeys(state.currentRecord!.world).isEmpty,"ordinary first weekly has no forced senior expiry")
        for choiceIndex in 0..<40 {
            state = try store.captureCurrent(); let w = state.currentRecord!.world
            let expired = w.state["players"]!.array!.first(where:{$0["club_key"]?.integer == Int64(human) && ($0["age"]?.integer ?? 0) >= 18 && ($0["contract"]?["expires_tick"]?.integer ?? 1) <= 1})
            let action:LocalGameAction
            if let p = expired { action = .releasePlayer(Int(p["player_key"]!.integer!)) }
            else if let t = w.state["living"]?["youth"]?["trialists"]?.array?.first(where:{$0["review_pending"] == .bool(true)}) { action = .releaseTrialist(t["trialist_key"]!.string!) }
            else if try !LocalContinuationRules.offerKeys(w).isEmpty { action = .reviewOffers }
            else { break }
            _ = try value(await controller.perform(action,careerID:id,expectedAccountRevision:state.account.revision,origin:origin),stage:"generated-required-choice-\(choiceIndex+1)")
        }
        state = try store.captureCurrent()
        try check(state.currentRecord!.continuation == .office && !LocalContinuationRules.requiresChoices(state.currentRecord!.world),"actual choices close Office")
        let record = state.currentRecord!, savedRevision = state.account.revision
        let restarted = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
        let newOrigin = restarted.context.current()
        _ = try value(await restarted.inspect(origin:newOrigin,library:true),stage:"office-restart-current-library")
        let resumed = try value(await restarted.inspect(origin:newOrigin),stage:"office-free-restart")
        try check(resumed["accountRevision"] == .integer(savedRevision) && resumed["credits"]?["balance"] == .integer(500),"restart free/no version change")
        try check(resumed["draftScope"] == created["draftScope"] && newOrigin != origin,"stable drafts/new epochs")
        try check(try store.resumeCurrent() == record,"world/report/selection/weekly/continuation coherent after restart")
        let sameViewOld = newOrigin; let changed = restarted.context.replaceView()
        if case .staleContext = await restarted.perform(.saveCurrent,careerID:id,expectedAccountRevision:savedRevision,origin:sameViewOld) { count += 1 } else { throw TestFailure(message:"same-document stale callback") }
        // Shared prospective encoders: no write/reservation on deterministic pending or metadata failure.
        let capture = try store.captureCurrent()
        try throwsError { _ = try store.preflight(capture:capture,action:.saveCareer,careerID:id,input:.object(["large":.string(String(repeating:"x",count:LocalCareerRecord.detailLimit))]),result:record) }
        var bad = record.world.state.object!, clubs = bad["clubs"]!.array!, club = clubs[human].object!
        club["name"] = .string(String(repeating:"x",count:4097)); clubs[human] = .object(club); bad["clubs"] = .array(clubs)
        let badRecord = try LocalCareerRecord(careerID:id,name:record.name,world:LocalWorldState(state:.object(bad)))
        try throwsError { _ = try store.preflight(capture:capture,action:.saveCareer,careerID:id,input:.object([:]),result:badRecord) }
        try check(try store.captureCurrent().account.revision == savedRevision && store.pendingWork() == nil,"preflight has zero durable effects")
        // Unknown Load after durable publication: ordinary retry blocked; free inspection discovers one debit.
        _ = try value(await restarted.inspect(origin:changed,library:true),stage:"paid-load-origin-current-library")
        faults.point = .afterHeadReplace
        try check(unknown(await restarted.load(careerID:id,expectedAccountRevision:savedRevision,origin:changed),stage:"actual-uncertain-paid-load"),"load outcomeUnknown")
        try check(unknown(await restarted.load(careerID:id,expectedAccountRevision:savedRevision,origin:changed)),"no hidden fresh retry")
        let afterLoad = try value(await restarted.inspect(origin:changed),stage:"post-load-free-reconciliation")
        try check(afterLoad["credits"]?["balance"] == .integer(499),"single actual debit recovered free")
        // Actual staged result interruption and fresh controller: no auto finish, explicit original recovery.
        let beforeSave = try store.captureCurrent()
        faults.point = .afterCandidateWrite
        try check(unknown(await restarted.perform(.saveCurrent,careerID:id,expectedAccountRevision:beforeSave.account.revision,origin:changed),stage:"actual-uncertain-staged-save"),"stage write unknown")
        let pending = try store.captureCurrent()
        try check(pending.account.pending?.action == .saveCareer && pending.stagedRecord == record,"original pending result retained")
        _ = try value(await restarted.inspect(origin:changed,library:true),stage:"same-view-original-save-pending-library")
        let recovery = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
        let recoveryOrigin = recovery.context.current()
        let pendingReply = try value(await recovery.inspect(origin:recoveryOrigin),stage:"original-save-pending-library")
        try check(pendingReply["pendingAction"]?["action"] == .string("saveLocalCareer") && pendingReply["pendingAction"]?["compatibility"] == .string("compatible") && pendingReply["pendingAction"]?["canFinish"] == .bool(true),"exact sanitized pending summary")
        try check(pendingReply["pendingAction"]?.object?.count == 3 && pendingReply["capabilities"]?["createCareer"] == .bool(false),"no input/source leak or new mutation while pending")
        try check(try store.captureCurrent().account.revision == pending.account.revision,"inspect no auto finish")
        let incompatible = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:try LocalRuleBinding(ruleManifestSHA256:String(repeating:"c",count:64)))
        if case .recoveryUnavailable = await incompatible.finishPending(expectedAccountRevision:pending.account.revision,origin:incompatible.context.current()) { count += 1 } else { throw TestFailure(message:"incompatible pending") }
        _ = try value(await recovery.finishPending(expectedAccountRevision:pending.account.revision,origin:recoveryOrigin),stage:"fresh-controller-original-save-recovered")
        try check(try store.captureCurrent().account.balance == 499 && store.pendingWork() == nil,"original recovery free")
        // Two independent captures/preparations: only the first source CAS can reserve.
        let a = try store.captureCurrent(), b = try store.captureCurrent()
        let pa = try store.preflight(capture:a,action:.saveCareer,careerID:id,input:.object([:]),result:record)
        let pb = try store.preflight(capture:b,action:.saveCareer,careerID:id,input:.object([:]),result:record)
        _ = try store.reservePrepared(pa,authorize:{})
        try throwsError { _ = try store.reservePrepared(pb,authorize:{}) }
        try throwsError { try store.stagePrepared(pa,authorize:{throw LocalControllerFailure.staleContext}) }
        try check(try store.captureCurrent().stagedRecord == nil,"stage admission actual hook")
        try store.stagePrepared(pa,authorize:{}); _ = try store.finish(pa.command)
        // Invalidation before lease rejects precomputed creation without durable acceptance.
        let cancelContext = LocalContextAuthority()
        let cancel = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding,context:cancelContext,seed:{ cancelContext.invalidate(); return 17 })
        let beforeCancel = try store.captureCurrent()
        if case .staleContext = await cancel.perform(.create(name:"Cancelled",club:"Other",country:"England"),careerID:nil,expectedAccountRevision:beforeCancel.account.revision,origin:cancelContext.current()) { count += 1 } else { throw TestFailure(message:"invalidate before admission") }
        try check(try store.captureCurrent().account.revision == beforeCancel.account.revision,"no accepted cancelled creation")
        // Already-admitted attempt can finish once while stale delivery is suppressed.
        let race = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding)
        var invalidated = false
        faults.hook = { point in if point == .afterHeadReplace && !invalidated { invalidated = true; race.context.invalidate() } }
        if case .staleContext = await race.perform(.saveCurrent,careerID:id,expectedAccountRevision:beforeCancel.account.revision,origin:race.context.current()) { count += 1 } else { throw TestFailure(message:"stale publication suppressed") }
        faults.hook = nil
        try check(try store.captureCurrent().account.pending == nil && store.captureCurrent().account.revision == beforeCancel.account.revision+2,"finite admitted sequence completes once")
        try check(try store.captureCurrent().currentRecord == record,"no mutation from save/recovery/load")
        // Accepted create interrupted before stage: fresh controller must use original seed/UUID exactly once.
        let beforeCreate = try store.captureCurrent()
        var pendingSeeds = 0
        let createPending = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding,seed:{pendingSeeds += 1; return 19})
        faults.point = .afterHeadReplace
        try check(unknown(await createPending.perform(.create(name:"Pending original",club:"Pending Club",country:"England"),careerID:nil,expectedAccountRevision:beforeCreate.account.revision,origin:createPending.context.current())),"accepted create reserve unknown")
        let originalPending = try store.captureCurrent(), originalCommand = originalPending.account.pending!
        try check(originalCommand.action == .createCareer && originalPending.stagedRecord == nil && pendingSeeds == 1,"original seed/input persisted before candidate")
        let createRecovery = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:binding,seed:{throw TestFailure(message:"recovery must not choose a new seed")})
        _ = try value(await createRecovery.inspect(origin:createRecovery.context.current()),stage:"original-create-pending-library")
        try check(try store.captureCurrent().account.revision == originalPending.account.revision,"create inspect no auto computation/finish")
        _ = try value(await createRecovery.finishPending(expectedAccountRevision:originalPending.account.revision,origin:createRecovery.context.current()),stage:"original-create-explicit-recovery")
        let recoveredCreate = try store.captureCurrent()
        try check(recoveredCreate.currentReference?.careerID == originalCommand.careerID && recoveredCreate.currentRecord?.world.state["base_seed"] == .integer(19),"original native UUID/seed recovered")
        try check(recoveredCreate.account.balance == 499 && pendingSeeds == 1 && recoveredCreate.account.pending == nil,"no duplicate grant/debit/rekey")
        try await actualExpiredChoice(root:root.appendingPathComponent("choice-context"),bundle:bundle,catalogue:catalogue,binding:binding,choicePath:args[3],aftermathPath:args[4])
        try classificationControls(bundle:bundle,catalogue:catalogue,binding:binding)
        try setupControls(bundle:bundle,catalogue:catalogue,binding:binding)
        try await conformanceControls(bundle:bundle,catalogue:catalogue,binding:binding)
        try writeCapture(args)
        print("PASS LocalController010 \(count) checks; actual generated first match/weekly/choices/restart, admission/CAS/preflight/unknown recovery")
    }
}
