import Foundation
import Darwin

private var first:[String:Any]=[:],second:[String:Any]=[:]
private var checks=0
private enum Failure:Error { case check(String) }
private func check(_ value:Bool,_ name:String)throws { checks+=1;if !value { throw Failure.check(name) } }
private func rejects(_ name:String,_ body:()async throws->Void)async throws { do { try await body() } catch { checks+=1;return };throw Failure.check("accepted "+name) }
private func raw(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private func envelope(_ value:Any)throws->Data { try raw(["data":value]) }
private var account:Int { second["account_id"] as! Int }
private var career:Int { second["career_id"] as! Int }
private var scope:JournalScope { try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account) }
private var canonical:[Any] { second["canonical"] as! [Any] }
private var key:String { canonical[4] as! String }
private func selection()->[String:Any] {
    return ["expected_version":canonical[5],"formation":canonical[8],"starting":canonical[9],"bench":canonical[10],"playback_mode":canonical[7],"tactics":Dictionary(uniqueKeysWithValues:zip(MatchIntent.fields,canonical[11] as! [String])),"individual_tactics":[:],"planned_substitutions":[]]
}
private func nextIntent()throws->MatchIntent {
    var input=selection();input["operation_id"]=key;input["fixture_index"] = -3
    return try MatchIntent(scope:scope,careerID:career,input:input)
}
private func seed(_ root:URL)throws->NativeCommandAdmission {
    let admission=try NativeCommandAdmission(directory:root,scope:scope)
    let intent=try MatchIntent(scope:scope,careerID:career,input:first["match_input"] as! [String:Any])
    _=try admission.beginMatch(intent);let lookup=try admission.beginMatchObservation()
    try admission.acknowledgeMatch(admission.observeMatch(lookup,data:raw(first["match_receipt"]!))) {}
    let stages=first["stages"] as! [String:[String:Any]],r=stages["4"]!["receipt"] as! [String:Any]
    let weekly=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:intent.operationID,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
    _=try admission.beginWeekly(weekly);let wl=try admission.beginWeeklyObservation();try admission.acknowledgeWeekly(admission.observeWeekly(wl,data:raw(r))) {}
    for n in 5...7 {
        let row=stages[String(n)]!,d=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:intent.operationID,input:row["command"] as! [String:Any])
        _=try admission.beginDecision(d);let dl=try admission.beginDecisionObservation();try admission.acknowledgeDecision(admission.observeDecision(dl,data:raw(row["receipt"]!))) {}
    }
    return admission
}
// Minimal RAW queue state is synthetic preflight input, not a saved game or reported outcome.
private func saved(_ version:Int=7)->[String:Any] {
    let effect=(first["match_receipt"] as! [String:Any])["effect"] as! [String:Any]
    var clubs=(0...175).map {["name":"Synthetic preflight club \($0)"]}
    clubs[0]["name"]=effect["home_club"] as? String;clubs[162]["name"]=effect["away_club"] as? String
    var report=effect;report["timeline"]=(1...(effect["action_count"] as! Int)).map {["action_id":String(format:"A%03d",$0)]}
    return ["career":["id":career,"version":version],"state":["football":["human_club_key":0,
     "calendar":["contract_tick":2,"tick":2,"season":1,"stage":"pre-season","friendly_results":[["home_club_key":0,"away_club_key":162,"home_goals":effect["home_goals"]!,"away_goals":effect["away_goals"]!]],"friendly_match_reports":[report],"friendly_opponents":[162,75,1,2]],"clubs":clubs,"fixtures":[["date":"2026-08-08","home_goals":NSNull(),"away_goals":NSNull()]],"economy":["market_tick":1],
     "players":[["club_key":0,"age":17,"contract":["expires_tick":1]]],
     "living":["manager":["status":"employed"],"youth":["trialists":[]]]]]]
}
private func invalidSaved(_ name:String)->[String:Any] {
    var data=saved(),state=data["state"] as! [String:Any],world=state["football"] as! [String:Any],calendar=world["calendar"] as! [String:Any]
    switch name {
    case "played":calendar["friendly_results"]=[]
    case "reports":calendar["friendly_match_reports"]=[]
    case "wrong-human":world["human_club_key"]=1
    case "wrong-opponent":calendar["friendly_opponents"]=[162,0,1,2]
    case "bad-clock":calendar["contract_tick"]=true
    case "invalid-date":world["fixtures"]=[["date":"2026-02-30","home_goals":NSNull(),"away_goals":NSNull()]]
    case "senior":world["players"]=[["club_key":0,"age":18,"contract":["expires_tick":1]]]
    case "review":world["living"]=["manager":["status":"employed"],"youth":["trialists":[["review_pending":true,"trial_matches_remaining":0,"trial_matches_completed":2]]]]
    default:break
    }
    world["calendar"]=calendar;state["football"]=world;data["state"]=state;return data
}
private final class Store:SessionSecretStore {
    var value:SavedSession?;func load(scope:String)->SavedSession? { value };func save(_ value:SavedSession) { self.value=value };func clear(scope:String) { value=nil }
}
private final class ProtocolStub:URLProtocol {
    static var handle:((URLRequest)throws->(Int,[String:String],Data))!
    override class func canInit(with request:URLRequest)->Bool { true }
    override class func canonicalRequest(for request:URLRequest)->URLRequest { request }
    override func startLoading() {
        do { let (status,headers,body)=try Self.handle(request);client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:status,httpVersion:"HTTP/1.1",headerFields:headers)!,cacheStoragePolicy:.notAllowed);client?.urlProtocol(self,didLoad:body);client?.urlProtocolDidFinishLoading(self) }
        catch { client?.urlProtocol(self,didFailWithError:error) }
    }
    override func stopLoading() {}
}
private func requestBody(_ request:URLRequest)throws->Data {
    if let data=request.httpBody { return data };guard let stream=request.httpBodyStream else { throw Failure.check("missing request") }
    stream.open();defer { stream.close() };var output=Data(),buffer=[UInt8](repeating:0,count:2048)
    while stream.hasBytesAvailable { let count=stream.read(&buffer,maxLength:buffer.count);guard count>=0 else { throw Failure.check("stream") };if count==0 { break };output.append(contentsOf:buffer.prefix(count)) };return output
}
private final class Server {
    var version=7,posts=0,weeklyPosts=0,decisionPosts=0
    var lost=false,before=false
    var invalidState:[String:Any]?
    func handle(_ r:URLRequest)throws->(Int,[String:String],Data) {
        let path=r.url!.path,h=["Content-Type":"application/json"],base="/api/v1/careers/\(career)"
        if path.isEmpty || path=="/" { return (200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=fixture; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data()) }
        if path=="/api/v1/auth/login" { return (200,h,try envelope(["authenticated":true])) }
        if path=="/api/v1/auth/me" { return (200,h,try envelope(["id":account,"email":"fixture@example.test","role":"player","account_state":"active"])) }
        if path==base { return (200,h,try envelope(invalidState ?? saved(version))) }
        if path==base+"/matches",r.httpMethod=="POST" {
            posts+=1;try check(try nextIntent().submissionJSON==raw(MatchJSON.parse(requestBody(r))),"actual second canonical bytes on typed POST")
            if before { throw URLError(.networkConnectionLost) };version=8
            if lost { throw URLError(.networkConnectionLost) };return (200,h,try envelope(["match":second["original_report"]!]))
        }
        let source=base+"/matches/"+key
        if path==source { var receipt=second["match_receipt"] as! [String:Any];if before { for key in ["intent_sha256","expected_version","result_version","effect","completed_at"] { receipt[key]=NSNull() };receipt["status"]="not_observed" };return (200,h,try envelope(receipt)) }
        if path==source+"/summary" { return (200,h,try envelope(second["summary"]!)) }
        let weekly=second["weekly_receipt"] as! [String:Any]
        if path==source+"/weekly-accounts",r.httpMethod=="POST" { weeklyPosts+=1;version=9;return (200,h,try envelope(weekly)) }
        if path==source+"/weekly-accounts/"+(weekly["operation_id"] as! String) { return (200,h,try envelope(weekly)) }
        let decision=second["decision_receipt"] as! [String:Any]
        if path==source+"/club-decisions",r.httpMethod=="POST" { decisionPosts+=1;version=10;return (200,h,try envelope(decision)) }
        if path==source+"/club-decisions/"+(decision["operation_id"] as! String) { return (200,h,try envelope(decision)) }
        if let stage=(second["stages"] as! [String:[String:Any]])[String(version)] {
            if path==base+"/economy" { return (200,h,try envelope(["finance":stage["finance"]!,"squad_contracts":stage["squad_contracts"]!])) }
            if path==base+"/living-career" { return (200,h,try envelope(stage["living"]!)) }
        }
        throw Failure.check("unexpected route "+path)
    }
}
private func matchRequest(_ action:CareerMatchAction,_ epoch:Int,token:String?=nil)throws->CareerMatchBridgeRequest {
    var body:[String:Any]=["version":1,"binding":"view","action":action.rawValue,"accountID":account,"epoch":epoch,"careerID":career]
    if action == .beginNext { body.merge(selection(),uniquingKeysWith:{$1}) };if let token { body["confirmationID"]=token }
    return try CareerMatchBridgeRequest(body:body,binding:"view")
}
@main struct CycleIntegrationTests {
    static func main()async throws {
        let apple=URL(fileURLWithPath:CommandLine.arguments.last!)
        first=try JSONSerialization.jsonObject(with:Data(contentsOf:apple.appendingPathComponent("NativeDecisionBridgeTests/fix-j02-public.json"))) as! [String:Any]
        second=try JSONSerialization.jsonObject(with:Data(contentsOf:apple.appendingPathComponent("NativeCareerCycleIntegrationTests/actual-second-friendly-public.json"))) as! [String:Any]
        if CommandLine.arguments.count>2,CommandLine.arguments[1]=="--crash" {
            let root=URL(fileURLWithPath:CommandLine.arguments[2]),boundary=CommandLine.arguments[3],admission=try seed(root),intent=try nextIntent()
            _=try admission.beginMatch(intent);let lookup=try admission.beginMatchObservation(),observation=try admission.observeMatch(lookup,data:raw(second["match_receipt"]!))
            if boundary=="stage" { var calls=0;try admission.acknowledgeMatch(observation) { calls+=1;if calls==2 { kill(getpid(),SIGKILL) } } }
            else {
                let journal=try MatchJournal(root:root,scope:scope),cycles=try NativeCareerCycle(directory:root,scope:scope,careerID:career),previous=try cycles.active()
                let localLookup=try journal.beginObservation(),local=try journal.observe(localLookup,receiptData:raw(second["match_receipt"]!))
                try journal.acknowledge(local) { try cycles.stage(intent:intent,observation:local,expectedPredecessor:previous) }
                if boundary=="witness" { _=try cycles.witness(journal.snapshot()!) };kill(getpid(),SIGKILL)
            };throw Failure.check("child survived")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        try check(try nextIntent().digest==(second["match_receipt"] as! [String:Any])["intent_sha256"] as? String,"actual second receipt matches unchanged canonical14")
        try NativeNextFriendlyPreflight.require(saved(),careerID:career,version:7,source:MatchEffect(object:(first["match_receipt"] as! [String:Any])["effect"] as! [String:Any]));try check(true,"expired owned minor is not a required senior decision")
        for (field,value):(String,Any) in [("age",18),("age",true),("age",17.5)] {
            var data=saved(),state=data["state"] as! [String:Any],world=state["football"] as! [String:Any],players=world["players"] as! [[String:Any]];players[0][field]=value;world["players"]=players;state["football"]=world;data["state"]=state
            try await rejects("raw required/malformed senior queue") { try NativeNextFriendlyPreflight.require(data,careerID:career,version:7,source:MatchEffect(object:(first["match_receipt"] as! [String:Any])["effect"] as! [String:Any])) }
        }
        for boundary in ["stage","ack","witness"] {
            let at=root.appendingPathComponent(boundary),child=Process();child.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);child.arguments=["--crash",at.path,boundary,apple.path];child.standardOutput=Pipe();child.standardError=Pipe();try child.run();child.waitUntilExit()
            try check(child.terminationReason == .uncaughtSignal && child.terminationStatus==SIGKILL,"actual second ack crash "+boundary)
            let admission=try NativeCommandAdmission(directory:at,scope:scope)
            if boundary=="stage" { try check(try admission.cycleStage(careerID:career) == .recover(.match),"staged next match beats oldDecision7/weekly4") }
            else {
                let server=Server();server.version=8;ProtocolStub.handle=server.handle
                let configuration=try SessionConfiguration(applicationBase:URL(string:scope.applicationBase)!,sessionCookieName:"gaffer_session")
                let broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration,protocolClasses:[ProtocolStub.self]),store:Store())
                _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
                let epoch=await broker.status().epoch,access=try NativeLoadAccess(accountID:account,epoch:epoch,viewID:"view",fences:[NativeLoadFence()])
                let restored=NativeFirstFriendlyController(broker:broker,directory:at)
                let result=try await restored.perform(matchRequest(.resume,epoch),access:access)
                try check((result.object["result"] as? [String:Any])?["presentation"] as? String == "compact","fresh direct resume repairs pointer before selecting old weekly source")
                try check(try admission.journeySource(careerID:career)?.intent.fixtureIndex == -3,"journeySource exposes repaired second source")
                try check(try admission.cycleStage(careerID:career) == .match(8),"actual admission repairs ack/witness before pointer publication")
                try check(server.posts==0,"local crash repair and direct resume never submit again")
            }
        }
        for scenario in ["normal","lost","before","played","reports","wrong-human","wrong-opponent","bad-clock","invalid-date","senior","review"] {
            let at=root.appendingPathComponent(scenario),admission=try seed(at),server=Server();server.lost=scenario=="lost";server.before=scenario=="before";ProtocolStub.handle=server.handle
            let invalid = !["normal","lost","before"].contains(scenario)
            if invalid { server.invalidState=invalidSaved(scenario) }
            let configuration=try SessionConfiguration(applicationBase:URL(string:scope.applicationBase)!,sessionCookieName:"gaffer_session"),http=SessionHTTPClient(configuration:configuration,protocolClasses:[ProtocolStub.self])
            let broker=NativeSessionBroker(configuration:configuration,http:http,store:Store());_=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let status=await broker.status(),access=try NativeLoadAccess(accountID:account,epoch:status.epoch,viewID:"view",fences:[NativeLoadFence()])
            var minted=0
            let controller=NativeFirstFriendlyController(broker:broker,directory:at,operationID:{minted+=1;return key})
            if invalid {
                try await rejects("raw eligibility before native UUID "+scenario) { _=try await controller.perform(matchRequest(.beginNext,access.epoch),access:access) }
                try check(minted==0 && server.posts==0 && admission.matchSnapshot()?.intent.fixtureIndex == -4,"invalid next schedule/queues keep original journal and no UUID/POST")
                continue
            }
            let begin=try await controller.perform(matchRequest(.beginNext,access.epoch),access:access)
            try check(server.posts==1 && minted==1,"one deliberate native UUID/POST "+scenario)
            if scenario != "normal" {
                try check(begin.object["phase"] as? String == "unknown","loss stays pending")
                try check(try admission.cycleStage(careerID:career) == .recover(.match),"pending second match takes precedence")
                try check(try admission.decisionSource(careerID:career)?.intent.expectedVersion==6,"historical first outcome retained but not current recovery authority")
                let body:[String:Any]=["version":1,"binding":"view","accountID":account,"epoch":access.epoch,"careerID":career]
                var w=body;w["action"]=CareerWeeklyAction.status.rawValue
                let weekly=NativeWeeklyController(broker:broker,directory:at)
                try check(try await weekly.perform(CareerWeeklyBridgeRequest(body:w,binding:"view"),access:access).object["phase"] as? String == "empty","weekly status cannot hide pending second match")
                var d=body;d["action"]=CareerDecisionAction.status.rawValue
                let decision=NativeDecisionController(broker:broker,directory:at)
                try check(try await decision.perform(CareerDecisionBridgeRequest(body:d,binding:"view"),access:access).object["phase"] as? String == "empty","Decision7 status cannot hide pending second match")
            }
            let restored=NativeFirstFriendlyController(broker:broker,directory:at)
            if scenario=="before" {
                try await rejects("negative receipt never acknowledges") { _=try await restored.perform(matchRequest(.check,access.epoch),access:access) }
                try await rejects("pending cannot mint a replacement") { _=try await controller.perform(matchRequest(.beginNext,access.epoch),access:access) }
                try check(server.posts==1 && minted==1,"restart/negative checks no retry or new UUID");continue
            }
            if scenario=="lost" {
                let found=try await restored.perform(matchRequest(.check,access.epoch),access:access)
                _=try await restored.perform(matchRequest(.confirm,access.epoch,token:found.object["confirmationID"] as? String),access:access)
            } else {
                try check(begin.object["phase"] as? String == "confirmed","normal positive POST+latest receipt one-action acknowledgement")
                let full=try await controller.perform(matchRequest(.resume,access.epoch),access:access)
                try check((full.object["result"] as? [String:Any])?["presentation"] as? String == "full","actual received second full report retained transiently")
            }
            let compact=try await restored.perform(matchRequest(.resume,access.epoch),access:access)
            try check((compact.object["result"] as? [String:Any])?["presentation"] as? String == "compact","fresh controller uses honest compact, no fabricated frames")
            try check(try admission.decisionSource(careerID:career)==nil && admission.weeklySource(careerID:career)==nil,"old financial source no longer masks new cycle8")
            let wr=second["weekly_receipt"] as! [String:Any],weekly=NativeWeeklyController(broker:broker,directory:at,operationID:{wr["operation_id"] as! String})
            func weeklyRequest(_ action:CareerWeeklyAction)throws->CareerWeeklyBridgeRequest {
                var b:[String:Any]=["version":1,"binding":"view","action":action.rawValue,"accountID":account,"epoch":access.epoch,"careerID":career];if action == .begin { b["expected_version"]=8 };return try CareerWeeklyBridgeRequest(body:b,binding:"view")
            }
            try check(try await weekly.perform(weeklyRequest(.status),access:access).object["phase"] as? String == "due","second cycle weekly is due8")
            _=try await weekly.perform(weeklyRequest(.begin),access:access)
            try check(try admission.cycleStage(careerID:career) == .weekly(9) && server.weeklyPosts==1,"second source weekly receipt9 settles once")
            let dr=second["decision_receipt"] as! [String:Any],decision=NativeDecisionController(broker:broker,directory:at,operationID:{dr["operation_id"] as! String})
            var b:[String:Any]=["version":1,"binding":"view","action":CareerDecisionAction.status.rawValue,"accountID":account,"epoch":access.epoch,"careerID":career]
            try check(try await decision.perform(CareerDecisionBridgeRequest(body:b,binding:"view"),access:access).object["phase"] as? String == "due","actual second academy review requires explicit choice")
            b["action"]=CareerDecisionAction.begin.rawValue;b["expected_version"]=9;b["decisionAction"]="sign-trialist";b["trialist_key"]=(dr["effect"] as! [String:Any])["trialist_key"]
            _=try await decision.perform(CareerDecisionBridgeRequest(body:b,binding:"view"),access:access)
            try check(try admission.cycleStage(careerID:career) == .decision(10) && server.decisionPosts==1,"explicit academy outcome10 owns latest continuation")
            try check(server.posts==1 && minted==1,"all continuation calls free of another match POST")
        }
        print("Native cycle integration: \(checks) checks PASS; URLProtocol/synthetic preflight + actual public reports, not live HTTP/UI")
    }
}
