import Foundation
import Darwin

private var aFixture:[String:Any]=[:],aChecks=0
private enum ActualFailure:Error { case check(String) }
private func aCheck(_ value:Bool,_ label:String)throws { aChecks+=1;if !value { throw ActualFailure.check(label) } }
private func aReject(_ label:String,_ action:()async throws->Void)async throws { do { try await action() } catch { aChecks+=1;return };throw ActualFailure.check("accepted "+label) }
private func aRaw(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private func aEnvelope(_ value:Any)throws->Data { try aRaw(["data":value,"meta":["request_id":"native-fourth-fixture"]]) }
private var aAccount:Int { aFixture["account_id"] as! Int }
private var aCareer:Int { aFixture["career_id"] as! Int }
private var aScope:JournalScope { try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:aAccount) }
private func aRow(_ name:String)->[String:Any] { aFixture[name] as! [String:Any] }
private func aReceipt(_ name:String)->[String:Any] { aRow(name)["receipt"] as! [String:Any] }
private var aKey:String { aReceipt("fourth")["operation_id"] as! String }
private func aSeed(_ directory:URL)throws->NativeCommandAdmission {
    let admission=try NativeCommandAdmission(directory:directory,scope:aScope)
    func match(_ name:String)throws {
        let row=aRow(name),intent=try MatchIntent(scope:aScope,careerID:aCareer,input:row["original_command"] as! [String:Any])
        try aCheck(intent.digest==(row["receipt"] as! [String:Any])["intent_sha256"] as? String,"exact actual prior command digest "+name)
        _=try admission.beginMatch(intent);let lookup=try admission.beginMatchObservation();try admission.acknowledgeMatch(admission.observeMatch(lookup,data:aRaw(row["receipt"]!))) {}
        let receipt=row["weekly"] as! [String:Any],weekly=try WeeklyIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:intent.operationID,input:["operation_id":receipt["operation_id"]!,"expected_version":receipt["expected_version"]!])
        _=try admission.beginWeekly(weekly);let wl=try admission.beginWeeklyObservation();try admission.acknowledgeWeekly(admission.observeWeekly(wl,data:aRaw(receipt))) {}
    }
    func decision(_ value:[String:Any])throws {
        let receipt=value["receipt"] as! [String:Any],effect=receipt["effect"] as! [String:Any]
        let intent=try DecisionIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:effect["source_match_operation_id"] as! String,input:value["command"] as! [String:Any])
        _=try admission.beginDecision(intent);let lookup=try admission.beginDecisionObservation();try admission.acknowledgeDecision(admission.observeDecision(lookup,data:aRaw(receipt))) {}
    }
    try match("first");for value in aRow("first")["decisions"] as! [[String:Any]] { try decision(value) }
    try match("second");try decision(aRow("second_decision"));try match("third");return admission
}
private func aHistory(_ directory:URL)throws->[String:Data] {
    var result:[String:Data]=[:]
    for file in try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil) where file.pathExtension=="json" && ["journey-","weekly-cycle-","decision-result-","decision-latest-"].contains(where:{file.lastPathComponent.hasPrefix($0)}) {
        result[file.lastPathComponent]=try Data(contentsOf:file)
    };return result
}
private func aSelection()->[String:Any] {
    var value=aRow("fourth")["original_command"] as! [String:Any]
    value.removeValue(forKey:"operation_id");value.removeValue(forKey:"fixture_index");value["individual_tactics"] = value["individual_tactics"] ?? [:]
    return value
}
private func aRequest(_ action:CareerMatchAction,epoch:Int,token:String?=nil)throws->CareerMatchBridgeRequest {
    var body:[String:Any]=["version":1,"binding":"actual-fourth","action":action.rawValue,"accountID":aAccount,"epoch":epoch,"careerID":aCareer]
    if action == .beginFourth { body.merge(aSelection(),uniquingKeysWith:{$1}) };if let token { body["confirmationID"]=token }
    return try CareerMatchBridgeRequest(body:body,binding:"actual-fourth")
}
private final class ActualStore:SessionSecretStore {
    var value:SavedSession?;func load(scope:String)->SavedSession? { value };func save(_ value:SavedSession) { self.value=value };func clear(scope:String) { value=nil }
}
private final class ActualProtocol:URLProtocol {
    static var handler:((URLRequest)throws->(Int,[String:String],Data))!
    override class func canInit(with request:URLRequest)->Bool { true }
    override class func canonicalRequest(for request:URLRequest)->URLRequest { request }
    override func startLoading() {
        do { let (code,headers,data)=try Self.handler(request);client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:code,httpVersion:"HTTP/1.1",headerFields:headers)!,cacheStoragePolicy:.notAllowed);client?.urlProtocol(self,didLoad:data);client?.urlProtocolDidFinishLoading(self) }
        catch { client?.urlProtocol(self,didFailWithError:error) }
    }
    override func stopLoading() {}
}
private func aBody(_ request:URLRequest)throws->Data {
    if let data=request.httpBody { return data };guard let stream=request.httpBodyStream else { throw ActualFailure.check("body") }
    stream.open();defer { stream.close() };var data=Data(),bytes=[UInt8](repeating:0,count:4096)
    while stream.hasBytesAvailable { let count=stream.read(&bytes,maxLength:bytes.count);guard count>=0 else { throw ActualFailure.check("stream") };if count==0 { break };data.append(contentsOf:bytes.prefix(count)) };return data
}
private final class ActualServer {
    var version=12,posts=0,weeklyPosts=0
    var mode="normal",receiptFailure=false
    var overridePreflight:[String:Any]?
    var onReceipt:(()->Void)?
    func handle(_ request:URLRequest)throws->(Int,[String:String],Data) {
        let path=request.url!.path,headers=["Content-Type":"application/json"],base="/api/v1/careers/\(aCareer)"
        if path.isEmpty || path=="/" { return (200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=fixture; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data()) }
        if path=="/api/v1/auth/login" { return (200,headers,try aEnvelope(["authenticated":true])) }
        if path=="/api/v1/auth/me" { return (200,headers,try aEnvelope(["id":aAccount,"email":"fixture@example.test","role":"player","account_state":"active"])) }
        if path==base {
            if version==12 { return (200,headers,try aEnvelope(overridePreflight ?? aFixture["preflight"]!)) }
            let row=(aFixture["stages"] as! [String:[String:Any]])[String(version)]!
            return (200,headers,try aEnvelope(["career":row["career"]!,"state":[:]]))
        }
        if path==base+"/matches",request.httpMethod=="POST" {
            posts+=1
            let intent=try MatchIntent(scope:aScope,careerID:aCareer,input:MatchJSON.parse(aBody(request)))
            try aCheck(intent.digest==aReceipt("fourth")["intent_sha256"] as? String && intent.fixtureIndex == -1,"exact original positive fourth canonical reaches typed port")
            if mode=="before" { throw URLError(.networkConnectionLost) };version=13
            if mode=="lost" { throw URLError(.networkConnectionLost) }
            var report=aRow("fourth")["original_full_report"] as! [String:Any]
            if mode=="malformed" { report["frames"]=[] }
            return (200,headers,try aEnvelope(["match":report]))
        }
        for name in ["first","second","third","fourth"] {
            let row=aRow(name),receipt=row["receipt"] as! [String:Any],route=base+"/matches/"+(receipt["operation_id"] as! String)
            if path==route {
                if name=="fourth" {
                    onReceipt?()
                    if receiptFailure { return (503,headers,Data("{\"error\":{\"code\":\"receipt_unavailable\",\"message\":\"Unavailable\"}}".utf8)) }
                    if mode=="before" { var negative=receipt;negative["status"]="not_observed";for field in ["intent_sha256","expected_version","result_version","effect","completed_at"] { negative[field]=NSNull() };return (200,headers,try aEnvelope(negative)) }
                }
                return (200,headers,try aEnvelope(receipt))
            }
            if path==route+"/summary" { return (200,headers,try aEnvelope(row["summary"]!)) }
        }
        let weekly=aRow("fourth")["weekly"] as! [String:Any],route=base+"/matches/"+aKey+"/weekly-accounts"
        if path==route,request.httpMethod=="POST" {
            weeklyPosts+=1;let intent=try WeeklyIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:aKey,inputJSON:aBody(request))
            try aCheck(intent.digest==weekly["intent_sha256"] as? String,"actual fourth source weekly canonical")
            version=14;return (200,headers,try aEnvelope(weekly))
        }
        if path==route+"/"+(weekly["operation_id"] as! String) { return (200,headers,try aEnvelope(weekly)) }
        if let row=(aFixture["stages"] as! [String:[String:Any]])[String(version)],let models=row["models"] as? [String:Any] {
            if path==base+"/economy" { return (200,headers,try aEnvelope(models["economy"]!)) }
            if path==base+"/living-career" { return (200,headers,try aEnvelope(models["living"]!)) }
        }
        throw ActualFailure.check("unexpected test route")
    }
}
enum NativeFourthActualTests {
    static func run(_ apple:URL)async throws->Int {
        aFixture=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeFourthFriendlyTests/actual-fourth-public.json")));aChecks=0
        if CommandLine.arguments.count>2,CommandLine.arguments[2]=="--fourth-crash" {
            let directory=URL(fileURLWithPath:CommandLine.arguments[3]),boundary=CommandLine.arguments[4],a=try aSeed(directory)
            let intent=try MatchIntent(scope:aScope,careerID:aCareer,input:aRow("fourth")["original_command"] as! [String:Any])
            _=try a.beginMatch(intent);let lookup=try a.beginMatchObservation(),observation=try a.observeMatch(lookup,data:aRaw(aReceipt("fourth")))
            if boundary=="stage" { var calls=0;try a.acknowledgeMatch(observation) { calls+=1;if calls==2 { kill(getpid(),SIGKILL) } } }
            else {
                let journal=try MatchJournal(root:directory,scope:aScope),cycles=try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer)
                let lookup=try journal.beginObservation(),value=try journal.observe(lookup,receiptData:aRaw(aReceipt("fourth"))),previous=try cycles.active()
                try journal.acknowledge(value) { try cycles.stage(intent:intent,observation:value,expectedPredecessor:previous) }
                if boundary=="witness" { _=try cycles.witness(journal.snapshot()!) };kill(getpid(),SIGKILL)
            };throw ActualFailure.check("child survived")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        func environment(_ name:String)async throws->(NativeCommandAdmission,ActualServer,NativeSessionBroker,NativeLoadAccess,URL) {
            let directory=root.appendingPathComponent(name),admission=try aSeed(directory),server=ActualServer();ActualProtocol.handler=server.handle
            let configuration=try SessionConfiguration(applicationBase:URL(string:aScope.applicationBase)!,sessionCookieName:"gaffer_session")
            let broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration,protocolClasses:[ActualProtocol.self]),store:ActualStore())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let epoch=await broker.status().epoch,access=try NativeLoadAccess(accountID:aAccount,epoch:epoch,viewID:"actual-fourth",fences:[NativeLoadFence()])
            return (admission,server,broker,access,directory)
        }
        for mode in ["normal","lost","before","malformed","receipt-failure"] {
            let (a,server,broker,access,directory)=try await environment(mode);server.mode=mode;server.receiptFailure=mode=="receipt-failure"
            let old=try aHistory(directory),pointer=try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer).active()!
            var minted=0;let owner=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{minted+=1;return aKey})
            let reply=try await owner.perform(aRequest(.beginFourth,epoch:access.epoch),access:access)
            try aCheck(server.posts==1 && minted==1,"one typed fourth submission/native UUID "+mode)
            let fresh=NativeFirstFriendlyController(broker:broker,directory:directory)
            if mode != "normal" {
                try aCheck(reply.object["phase"] as? String=="unknown" && a.cycleStage(careerID:aCareer) == .recover(.match),"unknown fourth outranks completed second financial state")
                let cycle=try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer)
                try aCheck(try cycle.active()==pointer,"new source not published before actual acknowledgement")
                if mode=="before" {
                    try await aReject("not_observed fourth cannot confirm") { _=try await fresh.perform(aRequest(.check,epoch:access.epoch),access:access) }
                    try await aReject("unknown fourth cannot resume") { _=try await fresh.perform(aRequest(.resume,epoch:access.epoch),access:access) }
                    try await aReject("unknown fourth cannot mint again") { _=try await owner.perform(aRequest(.beginFourth,epoch:access.epoch),access:access) }
                    try aCheck(minted==1 && server.posts==1,"absence never rekeys/resubmits");continue
                }
                server.receiptFailure=false
                let found=try await fresh.perform(aRequest(.check,epoch:access.epoch),access:access)
                let token=found.object["confirmationID"] as! String
                server.receiptFailure=true
                try await aReject("new failed fourth observation invalidates older candidate") { _=try await fresh.perform(aRequest(.check,epoch:access.epoch),access:access) }
                try await aReject("old fourth token remains unusable") { _=try await fresh.perform(aRequest(.confirm,epoch:access.epoch,token:token),access:access) }
                server.receiptFailure=false
                let latest=try await fresh.perform(aRequest(.check,epoch:access.epoch),access:access)
                _=try await fresh.perform(aRequest(.confirm,epoch:access.epoch,token:latest.object["confirmationID"] as? String),access:access)
            } else {
                try aCheck(reply.object["phase"] as? String=="confirmed","live positive fourth plus exact receipt one-action acknowledgement")
                let full=try await owner.perform(aRequest(.resume,epoch:access.epoch),access:access),result=full.object["result"] as! [String:Any],report=result["match"] as! [String:Any]
                try aCheck(result["presentation"] as? String=="full" && report["fixture_index"] as? Int == -1 && report["competition_round"] as? Int==4,"genuine fourth full pair")
                try aCheck((report["frames"] as? [Any])?.count==479 && report["home_goals"] as? Int==3 && report["away_goals"] as? Int==2,"actual002 full frames and3–2 outcome unchanged")
            }
            let compact=try await fresh.perform(aRequest(.resume,epoch:access.epoch),access:access),result=compact.object["result"] as! [String:Any]
            try aCheck(result["presentation"] as? String=="compact" && result["resultingVersion"] as? Int==13 && result["match"]==nil,"fresh owner gets genuine compact13 without frame invention")
            let source=try a.journeySource(careerID:aCareer)!
            try aCheck(source.receipt.effect?.reportIdentitySHA256=="85cd2313ad7c30321b4febbd96df74c98a1d379b35a745be111b5d599ae7b14b","actual fourth report identity exact")
            let weeklyReceipt=aRow("fourth")["weekly"] as! [String:Any],weekly=NativeWeeklyController(broker:broker,directory:directory,operationID:{weeklyReceipt["operation_id"] as! String})
            func weeklyRequest(_ action:CareerWeeklyAction)throws->CareerWeeklyBridgeRequest {
                var body:[String:Any]=["version":1,"binding":"actual-fourth","action":action.rawValue,"accountID":aAccount,"epoch":access.epoch,"careerID":aCareer]
                if action == .begin { body["expected_version"]=13 };return try CareerWeeklyBridgeRequest(body:body,binding:"actual-fourth")
            }
            let due=try await weekly.perform(weeklyRequest(.status),access:access);try aCheck(due.object["phase"] as? String=="due","old weekly/Decision source cannot hide fourth due11")
            _=try await weekly.perform(weeklyRequest(.begin),access:access);let finance=try await weekly.perform(weeklyRequest(.resume),access:access)
            try aCheck((finance.object["result"] as? [String:Any])?["resultingVersion"] as? Int==14 && server.weeklyPosts==1,"one explicit fourth weekly returns actual14")
            let decision=NativeDecisionController(broker:broker,directory:directory)
            let request=try CareerDecisionBridgeRequest(body:["version":1,"binding":"actual-fourth","action":"careerDecisionStatus","accountID":aAccount,"epoch":access.epoch,"careerID":aCareer],binding:"actual-fourth")
            try aCheck(try await decision.perform(request,access:access).object["phase"] as? String=="empty","actual14 has no invented academy or senior choice")
            try aCheck(try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer).active()?.identity==NativeCareerCycleIdentity(source),"due→settled leaves immutable pointer valid")
            for (name,bytes) in old { try aCheck(try Data(contentsOf:directory.appendingPathComponent(name))==bytes,"old retained first/second/third outcomes/witnesses unchanged") }
            try aCheck(server.posts==1 && minted==1,"recovery/finance never resubmits original fourth")
        }
        for label in ["first-history","second-history","third-history","senior","review"] {
            let (_,server,broker,access,directory)=try await environment("preflight-"+label)
            var value=aFixture["preflight"] as! [String:Any],state=value["state"] as! [String:Any],world=state["football"] as! [String:Any]
            if label.hasSuffix("history") { var calendar=world["calendar"] as! [String:Any],reports=calendar["friendly_match_reports"] as! [[String:Any]];reports[label=="first-history" ? 0:(label=="second-history" ? 1:2)]["timeline"]=[];calendar["friendly_match_reports"]=reports;world["calendar"]=calendar }
            else if label=="senior" { var players=world["players"] as! [[String:Any]];let i=players.firstIndex {$0["club_key"] as? Int==0}!;players[i]["age"]=18;players[i]["contract"]=["expires_tick":0];world["players"]=players }
            else { var living=world["living"] as! [String:Any],youth=living["youth"] as! [String:Any];youth["trialists"]=[["review_pending":true,"trial_matches_remaining":0,"trial_matches_completed":2]];living["youth"]=youth;world["living"]=living }
            state["football"]=world;value["state"]=state;server.overridePreflight=value
            var minted=0;let owner=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{minted+=1;return aKey})
            try await aReject("actual-value derived negative before UUID "+label) { _=try await owner.perform(aRequest(.beginFourth,epoch:access.epoch),access:access) }
            try aCheck(minted==0 && server.posts==0,"invalid history/queue mints/submits nothing")
        }
        for boundary in ["stage","ack","witness"] {
            let directory=root.appendingPathComponent("crash-"+boundary),process=Process();process.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);process.arguments=[apple.path,"--fourth-crash",directory.path,boundary];process.standardOutput=Pipe();process.standardError=Pipe();try process.run();process.waitUntilExit()
            try aCheck(process.terminationReason == .uncaughtSignal && process.terminationStatus==SIGKILL,"real fourth acknowledgement SIGKILL "+boundary)
            let a=try NativeCommandAdmission(directory:directory,scope:aScope)
            if boundary=="stage" { try aCheck(try a.cycleStage(careerID:aCareer) == .recover(.match),"staged fourth remains unresolved and outranks old history");continue }
            let server=ActualServer();server.version=13;ActualProtocol.handler=server.handle
            let configuration=try SessionConfiguration(applicationBase:URL(string:aScope.applicationBase)!,sessionCookieName:"gaffer_session"),broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration,protocolClasses:[ActualProtocol.self]),store:ActualStore())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let epoch=await broker.status().epoch,access=try NativeLoadAccess(accountID:aAccount,epoch:epoch,viewID:"fresh-after-kill",fences:[NativeLoadFence()]),owner=NativeFirstFriendlyController(broker:broker,directory:directory)
            let resumed=try await owner.perform(aRequest(.resume,epoch:epoch),access:access)
            try aCheck((resumed.object["result"] as? [String:Any])?["presentation"] as? String=="compact" && server.posts==0,"direct fresh Resume first repairs fourth ack/witness→pointer without priming")
        }
        return aChecks
    }
}
