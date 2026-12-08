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
private var reviewKey:String { (aRow("review")["receipt"] as! [String:Any])["operation_id"] as! String }
private func aSeed(_ directory:URL,through:Int=3)throws->NativeCommandAdmission {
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
    if through==1 { return admission }
    try match("second");try decision(aRow("second_decision"));if through==2 { return admission }
    try match("third");return admission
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
    var version=12,posts=0,weeklyPosts=0,reviewPosts=0
    var reviewMode="normal",reviewReceiptFailure=false
    var mode="normal",receiptFailure=false
    var overridePreflight:[String:Any]?
    var overrideEconomy:[String:Any]?
    var onReceipt:(()->Void)?
    func handle(_ request:URLRequest)throws->(Int,[String:String],Data) {
        let path=request.url!.path,headers=["Content-Type":"application/json"],base="/api/v1/careers/\(aCareer)"
        if path.isEmpty || path=="/" { return (200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=fixture; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data()) }
        if path=="/api/v1/auth/login" { return (200,headers,try aEnvelope(["authenticated":true])) }
        if path=="/api/v1/auth/me" { return (200,headers,try aEnvelope(["id":aAccount,"email":"fixture@example.test","role":"player","account_state":"active"])) }
        if path==base+"/offer-reviews",request.httpMethod=="POST" {
            reviewPosts+=1
            let stage=(aFixture["stages"] as! [String:[String:Any]])["12"]!,models=stage["models"] as! [String:Any]
            let batch=try NativeOfferReviewBatch(saved:aFixture["preflight"] as! [String:Any],economy:models["economy"] as! [String:Any],careerID:aCareer)
            let intent=try OfferReviewIntent(scope:aScope,careerID:aCareer,inputJSON:aBody(request),witnessJSON:batch.witnessJSON)
            try aCheck(intent.digest==(aRow("review")["receipt"] as! [String:Any])["intent_sha256"] as? String,"actual complete batch canonical reaches private port")
            if reviewMode=="before" { throw URLError(.networkConnectionLost) };version=13
            if reviewMode=="lost" { throw URLError(.networkConnectionLost) }
            if reviewMode=="malformed" { return (200,headers,Data("{bad".utf8)) }
            return (200,headers,try aEnvelope(aRow("review")["receipt"]!))
        }
        if path==base+"/offer-reviews/"+reviewKey {
            if reviewReceiptFailure { return (503,headers,Data("{\"error\":{\"code\":\"receipt_unavailable\",\"message\":\"Unavailable\"}}".utf8)) }
            var receipt=aRow("review")["receipt"] as! [String:Any]
            if reviewMode=="before" { receipt["status"]="not_observed";for key in ["intent_sha256","expected_version","result_version","effect","completed_at"] { receipt[key]=NSNull() } }
            return (200,headers,try aEnvelope(receipt))
        }
        if path==base {
            if version==12 || version==13 { return (200,headers,try aEnvelope(overridePreflight ?? aFixture[version==12 ? "preflight":"match_preflight"]!)) }
            let row=(aFixture["stages"] as! [String:[String:Any]])[String(version)]!
            return (200,headers,try aEnvelope(row["saved"]!))
        }
        if path==base+"/matches",request.httpMethod=="POST" {
            posts+=1
            let intent=try MatchIntent(scope:aScope,careerID:aCareer,input:MatchJSON.parse(aBody(request)))
            try aCheck(intent.digest==aReceipt("fourth")["intent_sha256"] as? String && intent.fixtureIndex == -1,"exact original positive fourth canonical reaches typed port")
            if mode=="before" { throw URLError(.networkConnectionLost) };version=14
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
            version=15;return (200,headers,try aEnvelope(weekly))
        }
        if path==route+"/"+(weekly["operation_id"] as! String) { return (200,headers,try aEnvelope(weekly)) }
        if let row=(aFixture["stages"] as! [String:[String:Any]])[String(version)],let models=row["models"] as? [String:Any] {
            if path==base+"/economy" { return (200,headers,try aEnvelope(overrideEconomy ?? models["economy"]!)) }
            if path==base+"/living-career" { return (200,headers,try aEnvelope(models["living"]!)) }
        }
        throw ActualFailure.check("unexpected test route")
    }
}
private func reviewRequest(_ action:CareerOfferReviewAction,epoch:Int,version:Int=12,token:String?=nil)throws->CareerOfferReviewBridgeRequest {
    var body:[String:Any]=["version":1,"binding":"review","action":action.rawValue,"accountID":aAccount,"epoch":epoch,"careerID":aCareer]
    if action == .begin { body["expected_version"]=version };if let token { body["confirmationID"]=token }
    return try CareerOfferReviewBridgeRequest(body:body,binding:"review")
}
private func originalReview()throws->OfferReviewIntent {
    let stage=(aFixture["stages"] as! [String:[String:Any]])["12"]!,models=stage["models"] as! [String:Any]
    let batch=try NativeOfferReviewBatch(saved:aFixture["preflight"] as! [String:Any],economy:models["economy"] as! [String:Any],careerID:aCareer)
    let canonical=aRow("review")["canonical"] as! [Any]
    return try OfferReviewIntent(scope:aScope,careerID:aCareer,input:["operation_id":canonical[4],"expected_version":canonical[5],"source_match_operation_id":canonical[6],"weekly_operation_id":canonical[7],"offer_keys":canonical[8]],witness:MatchJSON.parse(batch.witnessJSON))
}
@main private struct OfferReviewBridgeTests {
    static func main()async throws {
        let apple=URL(fileURLWithPath:CommandLine.arguments[1]);aFixture=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeOfferReviewBridgeTests/actual-review-public.json")))
        if CommandLine.arguments.count>2,CommandLine.arguments[2]=="--review-crash" {
            let directory=URL(fileURLWithPath:CommandLine.arguments[3]),boundary=CommandLine.arguments[4],a=try aSeed(directory),intent=try originalReview()
            _=try a.beginOfferReview(intent);let lookup=try a.beginOfferReviewObservation(),observation=try a.observeOfferReview(lookup,data:aRaw(aRow("review")["receipt"]!))
            if boundary=="stage" { var calls=0;try a.acknowledgeOfferReview(observation) { calls+=1;if calls==2 { kill(getpid(),SIGKILL) } } }
            else {
                let journal=try OfferReviewJournal(root:directory,scope:aScope),store=try NativeOfferReviewContinuation(directory:directory,scope:aScope,careerID:aCareer)
                let lookup=try journal.beginObservation(),value=try journal.observe(lookup,receiptData:aRaw(aRow("review")["receipt"]!))
                try journal.acknowledge(value) { try store.stage(intent:intent,observation:value,financialDecisionOperationID:nil) }
                if boundary=="witness" { _=try store.witness(journal.snapshot()!) };kill(getpid(),SIGKILL)
            };throw ActualFailure.check("child survived")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        func environment(_ name:String)async throws->(NativeCommandAdmission,ActualServer,NativeSessionBroker,NativeLoadAccess,URL) {
            let directory=root.appendingPathComponent(name),a=try aSeed(directory),server=ActualServer();ActualProtocol.handler=server.handle
            let configuration=try SessionConfiguration(applicationBase:URL(string:aScope.applicationBase)!,sessionCookieName:"gaffer_session")
            let broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration,protocolClasses:[ActualProtocol.self]),store:ActualStore())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let epoch=await broker.status().epoch,access=try NativeLoadAccess(accountID:aAccount,epoch:epoch,viewID:"review",fences:[NativeLoadFence()])
            return (a,server,broker,access,directory)
        }
        let actual=try originalReview()
        try aCheck(actual.digest==(aRow("review")["receipt"] as! [String:Any])["intent_sha256"] as? String,"actual canonical9 and captured complete descriptors")
        for action in [CareerOfferReviewAction.status,.begin,.check,.confirm,.resume] {
            let token=action == .confirm ? String(repeating:"A",count:43):nil
            _=try reviewRequest(action,epoch:1,token:token)
            var body:[String:Any]=["version":1,"binding":"review","action":action.rawValue,"accountID":aAccount,"epoch":1,"careerID":aCareer,"offer_keys":["injected"]]
            if action == .begin { body["expected_version"]=12 };if let token { body["confirmationID"]=token }
            try await aReject("no client-selected batch on "+action.rawValue) { _=try CareerOfferReviewBridgeRequest(body:body,binding:"review") }
        }
        for mode in ["normal","lost","before","malformed","receipt-failure"] {
            let (a,server,broker,access,directory)=try await environment(mode);server.reviewMode=mode;server.reviewReceiptFailure=mode=="receipt-failure"
            let history=try aHistory(directory),pointer=try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer).active()!
            var minted=0;let owner=NativeOfferReviewController(broker:broker,directory:directory,operationID:{minted+=1;return reviewKey})
            let reply=try await owner.perform(reviewRequest(.begin,epoch:access.epoch),access:access)
            try aCheck(minted==1 && server.reviewPosts==1,"one original native review UUID/POST "+mode)
            let fresh=NativeOfferReviewController(broker:broker,directory:directory)
            if mode != "normal" {
                try aCheck(reply.object["phase"] as? String=="unknown" && a.cycleStage(careerID:aCareer) == .recover(.offerReview),"unknown review outranks all old financial completions")
                try await aReject("pending review blocks new load") { try a.locked { try a.validateNewLoad() } }
                try await aReject("pending review blocks fourth") { try a.requireNextMatch(careerID:aCareer,expectedVersion:12,targetFixtureIndex:-1) }
                try await aReject("pending review blocks weekly") { try a.requireWeeklyStageAvailable() }
                try await aReject("pending review blocks decision") { try a.requireDecisionStageAvailable() }
                try await aReject("no restart acknowledgement from server flags alone") { _=try await fresh.perform(reviewRequest(.resume,epoch:access.epoch),access:access) }
                try await aReject("no rekey") { _=try await owner.perform(reviewRequest(.begin,epoch:access.epoch),access:access) }
                if mode=="before" {
                    try await aReject("not_observed never clears original") { _=try await fresh.perform(reviewRequest(.check,epoch:access.epoch),access:access) }
                    try aCheck(minted==1 && server.reviewPosts==1 && a.offerReviewSnapshot()?.acknowledged==false,"absence retains pending intent/no retry");continue
                }
                server.reviewReceiptFailure=false
                let first=try await fresh.perform(reviewRequest(.check,epoch:access.epoch),access:access),token=first.object["confirmationID"] as! String
                if mode=="lost" {
                    let anotherView=try NativeLoadAccess(accountID:aAccount,epoch:access.epoch,viewID:"another-document",fences:[NativeLoadFence()])
                    try await aReject("old receipt token cannot cross view") { _=try await fresh.perform(reviewRequest(.confirm,epoch:access.epoch,token:token),access:anotherView) }
                    try await aReject("wrong epoch cannot confirm") { _=try await fresh.perform(reviewRequest(.confirm,epoch:access.epoch+1,token:token),access:access) }
                }
                server.reviewReceiptFailure=true
                try await aReject("new failed receipt invalidates previous") { _=try await fresh.perform(reviewRequest(.check,epoch:access.epoch),access:access) }
                try await aReject("stale opaque token rejected") { _=try await fresh.perform(reviewRequest(.confirm,epoch:access.epoch,token:token),access:access) }
                server.reviewReceiptFailure=false
                let latest=try await fresh.perform(reviewRequest(.check,epoch:access.epoch),access:access)
                _=try await fresh.perform(reviewRequest(.confirm,epoch:access.epoch,token:latest.object["confirmationID"] as? String),access:access)
            } else { try aCheck(reply.object["phase"] as? String=="confirmed","only live positive POST+strictlatest receipt normal acknowledgement") }
            let resumed=try await fresh.perform(reviewRequest(.resume,epoch:access.epoch),access:access),result=resumed.object["result"] as! [String:Any]
            try aCheck(Set(result.keys)==Set(["resultingVersion","review"]) && result["resultingVersion"] as? Int==13,"free coherent original reviewed head13")
            try aCheck(try NativeCareerCycle(directory:directory,scope:aScope,careerID:aCareer).active()==pointer,"review leaves immutable match/weekly witness pointer unchanged")
            let reviewSource=try a.offerReviewSource(careerID:aCareer)!
            try aCheck(reviewSource.financialDecisionOperationID==nil && reviewSource.intent.expectedVersion==12,"true thirdweekly12 predecessor retained explicitly")
            let match=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{aKey})
            _=try await match.perform(aRequest(.beginFourth,epoch:access.epoch),access:access)
            let full=try await match.perform(aRequest(.resume,epoch:access.epoch),access:access),matchResult=full.object["result"] as! [String:Any]
            try aCheck(matchResult["resultingVersion"] as? Int==14 && matchResult["presentation"] as? String=="full","review13 admits actual fourth14 without reverting reviewed world")
            let finance=aRow("fourth")["weekly"] as! [String:Any],weekly=NativeWeeklyController(broker:broker,directory:directory,operationID:{finance["operation_id"] as! String})
            func weeklyRequest(_ action:CareerWeeklyAction)throws->CareerWeeklyBridgeRequest {
                var body:[String:Any]=["version":1,"binding":"review","action":action.rawValue,"accountID":aAccount,"epoch":access.epoch,"careerID":aCareer]
                if action == .begin { body["expected_version"]=14 };return try CareerWeeklyBridgeRequest(body:body,binding:"review")
            }
            _=try await weekly.perform(weeklyRequest(.begin),access:access);_=try await weekly.perform(weeklyRequest(.resume),access:access)
            try aCheck(try a.cycleStage(careerID:aCareer) == .weekly(15),"new fourthweekly15 outranks historical thirdreview13")
            try await aReject("historical review cannot resume13 at15") { _=try await fresh.perform(reviewRequest(.resume,epoch:access.epoch),access:access) }
            let newState=try await fresh.perform(reviewRequest(.status,epoch:access.epoch),access:access)
            try aCheck(newState.object["phase"] as? String=="due","actual newly generated fourth offer still requires explicit review")
            let port=NativeOfferReviewPort(broker:broker,admission:a),batch=try await port.batch(careerID:aCareer,context:LoadSessionContext(scope:aScope,epoch:access.epoch),access:access)
            try aCheck(batch.0.keys==["market-4-3"] && batch.1.version==15,"derive only actual new unreviewed offer, never reuse three reviewed keys")
            for (name,data) in history { try aCheck(try Data(contentsOf:directory.appendingPathComponent(name))==data,"all three historical per-operation witnesses unchanged") }
            try aCheck(server.reviewPosts==1 && server.posts==1 && server.weeklyPosts==1 && minted==1,"no timer/restart/financial-step review retry")
        }
        for label in ["zero","eleven","raw-boolean","public-buyer","order","stale-version","unhealthy"] {
            let (_,server,broker,access,directory)=try await environment("negative-"+label)
            var saved=aFixture["preflight"] as! [String:Any],state=saved["state"] as! [String:Any],world=state["football"] as! [String:Any],raw=world["economy"] as! [String:Any]
            let stage=(aFixture["stages"] as! [String:[String:Any]])["12"]!,models=stage["models"] as! [String:Any]
            var economy=models["economy"] as! [String:Any],rows=raw["incoming_offers"] as! [[String:Any]],visible=economy["incoming_offers"] as! [[String:Any]]
            switch label {
            case "zero":rows=[];visible=[]
            case "eleven":rows=(0..<11).map { i in var r=rows[0];r["offer_key"]="synthetic-\(i)";return r };visible=(0..<11).map { i in var r=visible[0];r["offer_key"]="synthetic-\(i)";return r }
            case "raw-boolean":rows[0]["reviewed"]=0
            case "public-buyer":visible[0]["club_name"]="Wrong buyer"
            case "order":visible.reverse()
            case "unhealthy":var career=saved["career"] as! [String:Any];career["recovery_status"]="recovery_required";saved["career"]=career
            default:break
            }
            raw["incoming_offers"]=rows;world["economy"]=raw;state["football"]=world;saved["state"]=state;economy["incoming_offers"]=visible;server.overridePreflight=saved;server.overrideEconomy=economy
            var minted=0;let owner=NativeOfferReviewController(broker:broker,directory:directory,operationID:{minted+=1;return reviewKey})
            try await aReject("unsupported/incoherent batch before UUID "+label) { _=try await owner.perform(reviewRequest(.begin,epoch:access.epoch,version:label=="stale-version" ? 11:12),access:access) }
            try aCheck(minted==0 && server.reviewPosts==0,"invalid generation/batch creates no operation or POST")
        }
        for family in ["load","match","weekly","decision","initial-library"] {
            let (a,server,broker,access,directory)=try await environment("other-"+family)
            let key="00000000-0000-4000-8000-000000023999",third=aRow("third")["receipt"] as! [String:Any],weekly=aRow("third")["weekly"] as! [String:Any]
            switch family {
            case "load":let journal=try LoadJournal(directory:directory,scope:aScope,admission:a);_=try await journal.prepare(LoadIntent(scope:aScope,careerID:aCareer,idempotencyKey:key))
            case "match":var input=aRow("fourth")["original_command"] as! [String:Any];input["operation_id"]=key;input["expected_version"]=12;_=try a.beginMatch(MatchIntent(scope:aScope,careerID:aCareer,input:input))
            case "weekly":try WeeklyJournal(root:directory,scope:aScope).begin(WeeklyIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:third["operation_id"] as! String,input:["operation_id":key,"expected_version":12]))
            case "decision":try DecisionJournal(root:directory,scope:aScope).begin(DecisionIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:third["operation_id"] as! String,input:["operation_id":key,"weekly_operation_id":weekly["operation_id"]!,"expected_version":12,"action":"release-trialist","trialist_key":"synthetic-pending"]))
            default:break
            }
            var minted=0;let owner=NativeOfferReviewController(broker:broker,directory:family=="initial-library" ? root.appendingPathComponent("unearned"):directory,operationID:{minted+=1;return reviewKey})
            try await aReject("other pending/unearned local context blocks review "+family) { _=try await owner.perform(reviewRequest(.begin,epoch:access.epoch),access:access) }
            try aCheck(minted==0 && server.reviewPosts==0,"no UUID or POST while another family is unresolved")
        }
        let firstOnly=try aSeed(root.appendingPathComponent("decision-authority"),through:1),financial=try firstOnly.reviewFinancialContext(careerID:aCareer)
        let firstDecisions=aRow("first")["decisions"] as! [[String:Any]],lastFirst=firstDecisions.last!["receipt"] as! [String:Any]
        try aCheck(financial.version==7 && financial.decisionOperationID==lastFirst["operation_id"] as? String,"review captures exact actual current Decision7 identity, not weekly4")
        let after=try aSeed(root.appendingPathComponent("later-decision")),intent=try originalReview()
        _=try after.beginOfferReview(intent);let lookup=try after.beginOfferReviewObservation();try after.acknowledgeOfferReview(after.observeOfferReview(lookup,data:aRaw(aRow("review")["receipt"]!))) {}
        let later=try DecisionIntent(scope:aScope,careerID:aCareer,sourceMatchOperationID:intent.sourceMatchOperationID,input:["operation_id":"00000000-0000-4000-8000-000000023998","weekly_operation_id":intent.weeklyOperationID,"expected_version":13,"action":"release-trialist","trialist_key":"synthetic-prepared-only"])
        _=try after.beginDecision(later)
        try aCheck(try after.cycleStage(careerID:aCareer) == .recover(.decision),"prepared later Decision13 uses exact reviewed head/source/weekly; no target/result invented")
        for boundary in ["stage","ack","witness"] {
            let directory=root.appendingPathComponent("crash-"+boundary),process=Process();process.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);process.arguments=[apple.path,"--review-crash",directory.path,boundary];process.standardOutput=Pipe();process.standardError=Pipe();try process.run();process.waitUntilExit()
            try aCheck(process.terminationReason == .uncaughtSignal && process.terminationStatus==SIGKILL,"real review SIGKILL "+boundary)
            let a=try NativeCommandAdmission(directory:directory,scope:aScope)
            if boundary=="stage" { try aCheck(try a.cycleStage(careerID:aCareer) == .recover(.offerReview),"staged without actual ack stays unresolved") }
            let server=ActualServer();server.version=13;ActualProtocol.handler=server.handle
            let configuration=try SessionConfiguration(applicationBase:URL(string:aScope.applicationBase)!,sessionCookieName:"gaffer_session"),broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration,protocolClasses:[ActualProtocol.self]),store:ActualStore())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let epoch=await broker.status().epoch,access=try NativeLoadAccess(accountID:aAccount,epoch:epoch,viewID:"fresh-resume",fences:[NativeLoadFence()]),fresh=NativeOfferReviewController(broker:broker,directory:directory)
            if boundary=="stage" {
                let file=directory.appendingPathComponent("offer-review-v1-"+aScope.storageKey+".json"),before=try Data(contentsOf:file)
                try await aReject("staged receipt after kill cannot auto Resume") { _=try await fresh.perform(reviewRequest(.resume,epoch:epoch),access:access) }
                try await aReject("staged receipt after kill cannot use stale Confirm") { _=try await fresh.perform(reviewRequest(.confirm,epoch:epoch,token:String(repeating:"A",count:43)),access:access) }
                try aCheck(try Data(contentsOf:file)==before && a.offerReviewSnapshot()?.acknowledged==false,"pre-Check failures leave durable record/ack unchanged")
                let checked=try await fresh.perform(reviewRequest(.check,epoch:epoch),access:access)
                _=try await fresh.perform(reviewRequest(.confirm,epoch:epoch,token:checked.object["confirmationID"] as? String),access:access)
            }
            let resumed=try await fresh.perform(reviewRequest(.resume,epoch:epoch),access:access)
            try aCheck((resumed.object["result"] as? [String:Any])?["resultingVersion"] as? Int==13 && server.reviewPosts==0,"direct Resume first repairs durable ack/witness→latest publication")
        }
        let configuration=try SessionConfiguration(applicationBase:URL(string:aScope.applicationBase)!,sessionCookieName:"gaffer_session")
        try await aReject("generic WebKit POST remains denied") { _=try configuration.apiURL(path:"/careers/\(aCareer)/offer-reviews",method:"POST") }
        try await aReject("generic receipt GET remains denied") { _=try configuration.apiURL(path:"/careers/\(aCareer)/offer-reviews/"+reviewKey,method:"GET") }
        let http=SessionHTTPClient(configuration:configuration,protocolClasses:[ActualProtocol.self]);defer { http.close() }
        let payload=Data(repeating:32,count:512*1024+1)
        ActualProtocol.handler={_ in (200,["Content-Type":"application/json","Content-Length":String(payload.count)],payload)}
        let request=URLRequest(url:URL(string:aScope.applicationBase)!)
        try await aReject("narrow review reply budget rejects over512KiB") { _=try await http.send(request,budget:.nativeOfferReview) }
        try aCheck(try await http.send(request).data.count==payload.count && configuration.maximumReplyBytes==8*1024*1024,"generic configured8MiB unchanged by narrow review budget")
        print("Native offer-review integration: \(aChecks) checks PASS; actual public003 with URLProtocol faults and realSIGKILL, memory secrets; no live HTTP/UI claim")
    }
}
