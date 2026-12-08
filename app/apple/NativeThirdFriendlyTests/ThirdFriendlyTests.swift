import Foundation

private var first:[String:Any]=[:],second:[String:Any]=[:],checks=0
private enum Failure:Error { case check(String) }
private func check(_ value:Bool,_ name:String)throws { checks+=1;if !value { throw Failure.check(name) } }
private func rejects(_ name:String,_ body:()throws->Void)throws { do { try body() } catch { checks+=1;return };throw Failure.check("accepted "+name) }
private func raw(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private var account:Int { second["account_id"] as! Int }
private var career:Int { second["career_id"] as! Int }
private var scope:JournalScope { try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account) }
private var secondKey:String { (second["match_receipt"] as! [String:Any])["operation_id"] as! String }
private var firstKey:String { (first["match_receipt"] as! [String:Any])["operation_id"] as! String }
private let thirdKey="00000000-0000-4000-8000-000000020003"
private func nextInput()->[String:Any] {
    let c=second["canonical"] as! [Any]
    return ["operation_id":thirdKey,"expected_version":10,"fixture_index":-2,"playback_mode":"full","formation":c[8],"starting":c[9],"bench":c[10],"tactics":Dictionary(uniqueKeysWithValues:zip(MatchIntent.fields,c[11] as! [String])),"individual_tactics":[:],"planned_substitutions":[]]
}
private func seed(_ root:URL,twoCycles:Bool=true)throws->NativeCommandAdmission {
    let a=try NativeCommandAdmission(directory:root,scope:scope)
    let m=try MatchIntent(scope:scope,careerID:career,input:first["match_input"] as! [String:Any])
    _=try a.beginMatch(m);let ml=try a.beginMatchObservation();try a.acknowledgeMatch(a.observeMatch(ml,data:raw(first["match_receipt"]!))) {}
    let stages=first["stages"] as! [String:[String:Any]],r=stages["4"]!["receipt"] as! [String:Any]
    let w=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:m.operationID,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
    _=try a.beginWeekly(w);let wl=try a.beginWeeklyObservation();try a.acknowledgeWeekly(a.observeWeekly(wl,data:raw(r))) {}
    for n in 5...7 {
        let row=stages[String(n)]!,d=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:m.operationID,input:row["command"] as! [String:Any])
        _=try a.beginDecision(d);let l=try a.beginDecisionObservation();try a.acknowledgeDecision(a.observeDecision(l,data:raw(row["receipt"]!))) {}
    }
    if !twoCycles { return a }
    var input=nextInput();input["operation_id"]=secondKey;input["expected_version"]=7;input["fixture_index"] = -3
    let next=try MatchIntent(scope:scope,careerID:career,input:input)
    _=try a.beginMatch(next);let l=try a.beginMatchObservation();try a.acknowledgeMatch(a.observeMatch(l,data:raw(second["match_receipt"]!))) {}
    let wr=second["weekly_receipt"] as! [String:Any]
    let week=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:secondKey,input:["operation_id":wr["operation_id"]!,"expected_version":wr["expected_version"]!])
    _=try a.beginWeekly(week);let lookup=try a.beginWeeklyObservation();try a.acknowledgeWeekly(a.observeWeekly(lookup,data:raw(wr))) {}
    let dr=second["decision_receipt"] as! [String:Any],effect=dr["effect"] as! [String:Any]
    let decision=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:secondKey,input:["operation_id":dr["operation_id"]!,"weekly_operation_id":week.operationID,"expected_version":9,"action":"sign-trialist","trialist_key":effect["trialist_key"]!])
    _=try a.beginDecision(decision);let dl=try a.beginDecisionObservation();try a.acknowledgeDecision(a.observeDecision(dl,data:raw(dr))) {};return a
}
private func files(_ directory:URL)throws->[String:Data] {
    var result:[String:Data]=[:]
    for p in try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil) where p.pathExtension=="json" { result[p.lastPathComponent]=try Data(contentsOf:p) };return result
}
// Synthetic raw saved-state shapes only, using actual first/second public identity fields.
private func saved(_ effects:[MatchEffect])throws->[String:Any] {
    var clubs=(0..<176).map {["name":"Synthetic club \($0)"]},results=[[String:Any]](),reports=[[String:Any]]()
    for effect in effects {
        clubs[effect.homeClubKey]["name"]=effect.homeClub;clubs[effect.awayClubKey]["name"]=effect.awayClub
        results.append(["home_club_key":effect.homeClubKey,"away_club_key":effect.awayClubKey,"home_goals":effect.homeGoals,"away_goals":effect.awayGoals])
        reports.append(["fixture_index":effect.fixtureIndex,"fixture_date":effect.fixtureDate,"competition":effect.competition,"competition_round":effect.competitionRound,"home_club":effect.homeClub,"away_club":effect.awayClub,"home_goals":effect.homeGoals,"away_goals":effect.awayGoals,"final_seed":effect.finalSeed,"report_version":2,"engine_version":effect.engineVersion,"penalties":NSNull(),"timeline":(0..<effect.actionCount).map {["action_id":String(format:"A%03d",$0+1)]}])
    }
    return ["career":["id":career,"version":10],"state":["football":["human_club_key":0,"clubs":clubs,"players":[["club_key":0,"age":17,"contract":["expires_tick":1]]],"fixtures":[["date":"2026-08-08","home_goals":NSNull(),"away_goals":NSNull()]],"calendar":["friendly_results":results,"friendly_match_reports":reports,"friendly_opponents":[effects[0].awayClubKey,effects[1].homeClubKey,42,43],"contract_tick":2,"tick":2,"season":1,"stage":"pre-season"],"economy":["market_tick":2],"living":["manager":["status":"employed"],"youth":["trialists":[],"pending_review_count":999]]]]]
}
@main private struct ThirdFriendlyTests {
    static func main()async throws {
        let apple=URL(fileURLWithPath:CommandLine.arguments[1])
        if CommandLine.arguments.count>2,CommandLine.arguments[2]=="--third-crash" { _=try await NativeThirdActualTests.run(apple);return }
        first=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeDecisionBridgeTests/fix-j02-public.json")))
        second=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeCareerCycleIntegrationTests/actual-second-friendly-public.json")))
        let vectors=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeThirdFriendlyTests/third-intent-vectors.json")))
        for v in vectors["vectors"] as! [[String:Any]] {
            let s=try JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:v["account_id"] as! Int)
            let intent=try MatchIntent(scope:s,careerID:v["career_id"] as! Int,input:v["request"] as! [String:Any])
            try check(intent.digest==v["intent_sha256"] as? String,"approved synthetic third canonical digest unchanged")
            try check(try MatchJSON.ascii(v["canonical"]!)==String(intent.preimage.dropFirst("career-match:v1\n".count).dropLast()),"approved positional canonical14 unchanged")
        }
        for (index,round) in [(-4,1),(-3,2),(-2,3)] { try check(MatchIntent.supportedFriendlyRound(index)==round,"exact supported pair") }
        for index in [-5,-6,0,1] { try check(MatchIntent.supportedFriendlyRound(index)==nil,"unsupported fixture stays forbidden") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        let ready=root.appendingPathComponent("ready"),a=try seed(ready),cycles=try NativeCareerCycle(directory:ready,scope:scope,careerID:career)
        let secondPointer=try cycles.active()!,firstPointer=try cycles.predecessor(of:secondPointer)!
        try check(secondPointer.identity.sourceOperationID==secondKey && firstPointer.identity.sourceOperationID==firstKey,"first is obtained from exact durable second predecessor, no scan")
        let history=try a.nextMatchSources(careerID:career,expectedVersion:10,targetFixtureIndex:-2)
        try check(history.map {$0.intent.fixtureIndex} == [-4,-3] && history.allSatisfy {$0.phase == .settled},"strict two witnessed financial history sources")
        let effects=history.map {$0.receipt.effect!},data=try saved(effects)
        try NativeNextFriendlyPreflight.require(data,careerID:career,version:10,sources:effects,targetFixtureIndex:-2)
        try check(true,"synthetic raw preparation accepts expired minor and ignores stale display counter")
        for label in ["first-score","second-score","first-report","second-report","first-actions","second-actions","count","opponent","date","clock","senior","academy"] {
            var value=data,state=value["state"] as! [String:Any],world=state["football"] as! [String:Any],calendar=world["calendar"] as! [String:Any]
            switch label {
            case "first-score","second-score":var rows=calendar["friendly_results"] as! [[String:Any]];rows[label=="first-score" ? 0:1]["home_goals"]=99;calendar["friendly_results"]=rows
            case "first-report","second-report":var rows=calendar["friendly_match_reports"] as! [[String:Any]];rows[label=="first-report" ? 0:1]["competition_round"]=99;calendar["friendly_match_reports"]=rows
            case "first-actions","second-actions":var rows=calendar["friendly_match_reports"] as! [[String:Any]];rows[label=="first-actions" ? 0:1]["timeline"]=[];calendar["friendly_match_reports"]=rows
            case "count":calendar["friendly_results"]=[]
            case "opponent":calendar["friendly_opponents"]=[162,75,0,43]
            case "date":world["fixtures"]=[["date":"2026-08-15","home_goals":NSNull(),"away_goals":NSNull()]]
            case "clock":calendar["contract_tick"]=true
            case "senior":world["players"]=[["club_key":0,"age":18,"contract":["expires_tick":1]]]
            default:world["living"]=["manager":["status":"employed"],"youth":["trialists":[["review_pending":true,"trial_matches_remaining":0,"trial_matches_completed":2]]]]
            }
            world["calendar"]=calendar;state["football"]=world;value["state"]=state
            try rejects("raw preparation rejects "+label) { try NativeNextFriendlyPreflight.require(value,careerID:career,version:10,sources:effects,targetFixtureIndex:-2) }
        }
        try rejects("second alone cannot replace both history identities") { try NativeNextFriendlyPreflight.require(data,careerID:career,version:10,sources:[effects[1]],targetFixtureIndex:-2) }
        try rejects("history order is fixed") { try NativeNextFriendlyPreflight.require(data,careerID:career,version:10,sources:Array(effects.reversed()),targetFixtureIndex:-2) }
        var selection=nextInput();selection.removeValue(forKey:"operation_id");selection.removeValue(forKey:"fixture_index")
        for (name,index) in [("beginFirstFriendly",-4),("beginNextFriendly",-3),("beginThirdFriendly",-2)] {
            var body=selection;body.merge(["version":1,"binding":"view","action":name,"accountID":account,"epoch":1,"careerID":career],uniquingKeysWith:{$1})
            let request=try CareerMatchBridgeRequest(body:body,binding:"view")
            try check(try request.intent(scope:scope,operationID:thirdKey).fixtureIndex==index,"literal fixes its own native fixture only")
            body["fixture_index"] = -2;try rejects("JS cannot select fixture even on third action") { _=try CareerMatchBridgeRequest(body:body,binding:"view") }
        }
        let firstOnly=root.appendingPathComponent("first-only"),old=try seed(firstOnly,twoCycles:false),unchanged=try files(firstOnly)
        let third=try MatchIntent(scope:scope,careerID:career,input:nextInput())
        try rejects("healthy first closure is not second authority") { _=try old.beginMatch(third) };try check(try files(firstOnly)==unchanged,"rejected source cannot persist a new plan/journal")
        let preserved=try files(ready),created=try a.beginMatch(third)
        try check(try a.cycleStage(careerID:career) == .recover(.match),"pending third outranks old Decision10/weekly9")
        try check(try cycles.active()==secondPointer,"old active source remains until actual new acknowledgement")
        let context=try LoadSessionContext(scope:scope,epoch:1),permit=NativeMatchDispatchPermit(intent:third,revision:created.revision,context:context)
        let historicalFile=ready.appendingPathComponent("journey-cycle-v1-"+scope.storageKey+"-\(career)-"+journalSHA256(Data(firstKey.utf8))+".json"),bytes=try Data(contentsOf:historicalFile)
        try Data("torn".utf8).write(to:historicalFile);var consumed=0
        try rejects("final permit rechecks first history after preparation") { try a.authorizeMatchDispatch(intent:third,revision:created.revision) { try permit.consume(intent:third,revision:created.revision,context:context);consumed+=1 } }
        try check(consumed==0,"corrupt first history does not consume one-use permit")
        try bytes.write(to:historicalFile)
        try a.authorizeMatchDispatch(intent:third,revision:created.revision) { try permit.consume(intent:third,revision:created.revision,context:context);consumed+=1 }
        try rejects("permit cannot be reused") { try a.authorizeMatchDispatch(intent:third,revision:created.revision) { try permit.consume(intent:third,revision:created.revision,context:context);consumed+=1 } }
        try check(consumed==1,"prepared-only valid permit is one-use; no HTTP is issued")
        for (name,bytes) in preserved where name.hasPrefix("journey-") || name.hasPrefix("weekly-cycle-") || name.hasPrefix("decision-result-") {
            try check(try Data(contentsOf:ready.appendingPathComponent(name))==bytes,"earlier per-operation outcome bytes unchanged")
        }
        try check(try MatchJournal(root:ready,scope:scope).snapshot()?.intent==third,"new reader preserves prepared third intent across fresh instance")
        print("Native third preparation: \(checks) checks PASS; synthetic request/raw-state negatives and actual prior public history only; no third result/HTTP claim")
        let actual=try await NativeThirdActualTests.run(apple)
        print("Native third actual fixture: \(actual) checks PASS; genuine public003, URLProtocol faults and real file/SIGKILL recovery; no live HTTP/UI claim")
    }
}
