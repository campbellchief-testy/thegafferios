import Foundation

private var fixture:[String:Any]=[:],checks=0
private enum Failure:Error { case check(String) }
private func check(_ value:Bool,_ name:String)throws { checks+=1;if !value { throw Failure.check(name) } }
private func rejects(_ name:String,_ action:()throws->Void)throws { do { try action() } catch { checks+=1;return };throw Failure.check("accepted "+name) }
private func raw(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private var account:Int { fixture["account_id"] as! Int }
private var career:Int { fixture["career_id"] as! Int }
private var scope:JournalScope { try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account) }
private let fourthKey="00000000-0000-4000-8000-000000022004"
private func row(_ name:String)->[String:Any] { fixture[name] as! [String:Any] }
private func seed(_ directory:URL,third:Bool=true)throws->NativeCommandAdmission {
    let a=try NativeCommandAdmission(directory:directory,scope:scope)
    func match(_ name:String)throws {
        let value=row(name),intent=try MatchIntent(scope:scope,careerID:career,input:value["original_command"] as! [String:Any])
        _=try a.beginMatch(intent);let lookup=try a.beginMatchObservation();try a.acknowledgeMatch(a.observeMatch(lookup,data:raw(value["receipt"]!))) {}
        let r=value["weekly"] as! [String:Any],week=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:intent.operationID,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
        _=try a.beginWeekly(week);let wl=try a.beginWeeklyObservation();try a.acknowledgeWeekly(a.observeWeekly(wl,data:raw(r))) {}
    }
    func decision(_ value:[String:Any])throws {
        let receipt=value["receipt"] as! [String:Any],effect=receipt["effect"] as! [String:Any],intent=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:effect["source_match_operation_id"] as! String,input:value["command"] as! [String:Any])
        _=try a.beginDecision(intent);let lookup=try a.beginDecisionObservation();try a.acknowledgeDecision(a.observeDecision(lookup,data:raw(receipt))) {}
    }
    try match("first");for value in row("first")["decisions"] as! [[String:Any]] { try decision(value) }
    try match("second");try decision(row("second_decision"));if third { try match("third") };return a
}
private func input()->[String:Any] {
    var value=row("third")["original_command"] as! [String:Any]
    value["operation_id"]=fourthKey;value["expected_version"]=12;value["fixture_index"] = -1;return value
}
// Synthetic eligibility state using genuine prior identity fields, not a fourth outcome.
private func saved(_ sources:[NativeJourneySource])throws->[String:Any] {
    var value=fixture["preflight"] as! [String:Any],state=value["state"] as! [String:Any],world=state["football"] as! [String:Any],calendar=world["calendar"] as! [String:Any]
    calendar["friendly_results"]=sources.map { let e=$0.receipt.effect!;return ["home_club_key":e.homeClubKey,"away_club_key":e.awayClubKey,"home_goals":e.homeGoals,"away_goals":e.awayGoals] }
    calendar["friendly_match_reports"]=sources.map { source -> [String:Any] in
        let e=source.receipt.effect!
        return ["fixture_index":e.fixtureIndex,"fixture_date":e.fixtureDate,"competition":e.competition,"competition_round":e.competitionRound,"home_club":e.homeClub,"away_club":e.awayClub,"home_goals":e.homeGoals,"away_goals":e.awayGoals,"final_seed":e.finalSeed,"report_version":2,"engine_version":e.engineVersion,"penalties":NSNull(),"timeline":(0..<e.actionCount).map {["action_id":String(format:"A%03d",$0+1)]}]
    }
    world["calendar"]=calendar;state["football"]=world;value["state"]=state
    var head=value["career"] as! [String:Any];head["version"]=12;value["career"]=head;return value
}
@main private struct FourthFriendlyTests {
    static func main()async throws {
        let apple=URL(fileURLWithPath:CommandLine.arguments[1]);fixture=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeThirdFriendlyTests/actual-third-public.json")))
        if CommandLine.arguments.count>2,CommandLine.arguments[2]=="--fourth-crash" { _=try await NativeFourthActualTests.run(apple);return }
        let vectors=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeFourthFriendlyTests/fourth-intent-vectors.json")))
        for value in vectors["vectors"] as! [[String:Any]] {
            let vectorScope=try JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:value["account_id"] as! Int),intent=try MatchIntent(scope:vectorScope,careerID:value["career_id"] as! Int,input:value["request"] as! [String:Any])
            try check(intent.digest==value["intent_sha256"] as? String,"synthetic fourth canonical14 digest")
            try check(try MatchJSON.ascii(value["canonical"]!)==String(intent.preimage.dropFirst("career-match:v1\n".count).dropLast()),"exact fourth positional bytes")
        }
        for (index,round) in [(-4,1),(-3,2),(-2,3),(-1,4)] { try check(MatchIntent.supportedFriendlyRound(index)==round,"exact bounded pair") }
        for index in [-5,0,1] { try check(MatchIntent.supportedFriendlyRound(index)==nil,"no fifth or league capability") }
        var body=input();body.removeValue(forKey:"operation_id");body.removeValue(forKey:"fixture_index");body["individual_tactics"] = [:]
        body.merge(["version":1,"binding":"fourth","action":"beginFourthFriendly","accountID":account,"epoch":1,"careerID":career],uniquingKeysWith:{$1})
        let request=try CareerMatchBridgeRequest(body:body,binding:"fourth")
        try check(request.action == .beginFourth && request.action.fixtureIndex == -1,"fourth action fixed privately")
        for key in ["fixture_index","operation_id","source_match_operation_id"] { var injected=body;injected[key]=1;try rejects("JS selector "+key) { _=try CareerMatchBridgeRequest(body:injected,binding:"fourth") } }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        let directory=root.appendingPathComponent("ready"),a=try seed(directory),cycles=try NativeCareerCycle(directory:directory,scope:scope,careerID:career),pointer=try cycles.active()!
        let history=try a.nextMatchSources(careerID:career,expectedVersion:12,targetFixtureIndex:-1)
        try check(history.map {$0.intent.fixtureIndex} == [-4,-3,-2],"all three exact witnessed settled predecessors")
        let oldDecision=row("second_decision")["receipt"] as! [String:Any],oldKey=oldDecision["operation_id"] as! String
        let oldFile=directory.appendingPathComponent("decision-result-v1-"+scope.storageKey+"-\(career)-"+journalSHA256(Data(oldKey.utf8))+".json"),oldBytes=try Data(contentsOf:oldFile)
        try check((oldDecision["expected_version"] as? Int)==9,"actual old second Decision10 cannot mask third weekly12 with no new decision")
        for label in ["unknown-source","wrong-weekly","newer-version"] {
            var envelope=try MatchJSON.parse(oldBytes),record=try MatchJSON.parse(Data(base64Encoded:envelope["payload"] as! String)!)
            if label=="unknown-source" { record["sourceMatchOperationID"]="00000000-0000-4000-8000-000000099999" }
            else {
                var submission=try MatchJSON.parse(Data(base64Encoded:record["submission"] as! String)!)
                if label=="wrong-weekly" { submission["weekly_operation_id"]="00000000-0000-4000-8000-000000099999" } else { submission["expected_version"]=99 }
                record["submission"]=try raw(submission).base64EncodedString()
            }
            let payload=try raw(record);envelope["payload"]=payload.base64EncodedString();envelope["checksum"]=journalSHA256(payload);try raw(envelope).write(to:oldFile)
            try rejects("rechecksummed malformed historical Decision "+label) { try a.requireNextMatch(careerID:career,expectedVersion:12,targetFixtureIndex:-1) }
            try oldBytes.write(to:oldFile)
        }
        try check(try cycles.predecessors(of:pointer,count:2).map {$0.identity.sourceOperationID} == history.prefix(2).reversed().map {$0.intent.operationID},"immutable plan chain no history scan")
        try rejects("unbounded predecessor walk") { _=try cycles.predecessors(of:pointer,count:3) }
        let effects=history.map {$0.receipt.effect!},value=try saved(history)
        try NativeNextFriendlyPreflight.require(value,careerID:career,version:12,sources:effects,targetFixtureIndex:-1);try check(true,"synthetic preflight with genuine three identities")
        for slot in 0..<3 {
            for field in ["score","report","actions"] {
                var changed=value,state=changed["state"] as! [String:Any],world=state["football"] as! [String:Any],calendar=world["calendar"] as! [String:Any]
                if field=="score" { var rows=calendar["friendly_results"] as! [[String:Any]];rows[slot]["home_goals"]=99;calendar["friendly_results"]=rows }
                else { var rows=calendar["friendly_match_reports"] as! [[String:Any]];if field=="report" { rows[slot]["competition_round"]=99 } else { rows[slot]["timeline"]=[] };calendar["friendly_match_reports"]=rows }
                world["calendar"]=calendar;state["football"]=world;changed["state"]=state
                try rejects("each raw historical identity "+String(slot)+field) { try NativeNextFriendlyPreflight.require(changed,careerID:career,version:12,sources:effects,targetFixtureIndex:-1) }
            }
        }
        for label in ["target-human","league-date","played","clock","senior","academy"] {
            var changed=value,state=changed["state"] as! [String:Any],world=state["football"] as! [String:Any],calendar=world["calendar"] as! [String:Any]
            switch label {
            case "target-human":var opponents=calendar["friendly_opponents"] as! [Any];opponents[3]=world["human_club_key"]!;calendar["friendly_opponents"]=opponents
            case "league-date":var fixtures=world["fixtures"] as! [[String:Any]];fixtures[0]["date"]="2026-08-15";world["fixtures"]=fixtures
            case "played":var fixtures=world["fixtures"] as! [[String:Any]];fixtures[0]["home_goals"]=0;world["fixtures"]=fixtures
            case "clock":calendar["contract_tick"]=true
            case "senior":var players=world["players"] as! [[String:Any]];let human=world["human_club_key"] as! Int;let i=players.firstIndex {$0["club_key"] as? Int==human}!;players[i]["age"]=18;players[i]["contract"]=["expires_tick":0];world["players"]=players
            default:var living=world["living"] as! [String:Any],youth=living["youth"] as! [String:Any];youth["trialists"]=[["review_pending":true,"trial_matches_remaining":0,"trial_matches_completed":3]];living["youth"]=youth;world["living"]=living
            }
            world["calendar"]=calendar;state["football"]=world;changed["state"]=state
            try rejects("fourth preflight "+label) { try NativeNextFriendlyPreflight.require(changed,careerID:career,version:12,sources:effects,targetFixtureIndex:-1) }
        }
        let earlier=try seed(root.appendingPathComponent("only-second"),third:false)
        try rejects("second cannot substitute for immediate third") { try earlier.requireNextMatch(careerID:career,expectedVersion:10,targetFixtureIndex:-1) }
        try rejects("stale financial head") { try a.requireNextMatch(careerID:career,expectedVersion:11,targetFixtureIndex:-1) }
        let intent=try MatchIntent(scope:scope,careerID:career,input:input()),snapshot=try a.beginMatch(intent),context=try LoadSessionContext(scope:scope,epoch:1),permit=NativeMatchDispatchPermit(intent:intent,revision:snapshot.revision,context:context)
        try check(try a.cycleStage(careerID:career) == .recover(.match),"pending fourth outranks old completions")
        try check(try cycles.active()==pointer,"no pointer publication before real acknowledgement")
        let first=history[0],file=directory.appendingPathComponent("journey-cycle-v1-"+scope.storageKey+"-\(career)-"+journalSHA256(Data(first.intent.operationID.utf8))+".json"),bytes=try Data(contentsOf:file)
        try Data("torn".utf8).write(to:file);var consumed=0
        try rejects("final permit revalidates oldest witness") { try a.authorizeMatchDispatch(intent:intent,revision:snapshot.revision) { try permit.consume(intent:intent,revision:snapshot.revision,context:context);consumed+=1 } }
        try check(consumed==0,"corrupt predecessor consumes no permit")
        try bytes.write(to:file);try a.authorizeMatchDispatch(intent:intent,revision:snapshot.revision) { try permit.consume(intent:intent,revision:snapshot.revision,context:context);consumed+=1 }
        try rejects("no repeated permit") { try a.authorizeMatchDispatch(intent:intent,revision:snapshot.revision) { try permit.consume(intent:intent,revision:snapshot.revision,context:context) } }
        try check(consumed==1,"one-use prepared permit only; no HTTP/result invented")
        print("Native fourth preparation: \(checks) checks PASS; synthetic eligibility with genuine prior history; no fourth result/HTTP claim")
        let actual=try await NativeFourthActualTests.run(apple)
        print("Native fourth actual fixture: \(actual) checks PASS; genuine public HTTP002, URLProtocol faults and real SIGKILL recovery; no live HTTP/UI claim")
    }
}
