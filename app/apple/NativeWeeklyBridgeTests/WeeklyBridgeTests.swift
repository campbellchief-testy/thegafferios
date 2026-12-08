import Foundation
import Darwin

private enum Failure: Error { case check(String) }
private var checks = 0
private func check(_ value:Bool,_ label:String) throws { checks += 1;if !value {throw Failure.check(label)} }
private func rejects(_ label:String,_ action:()async throws->Void) async throws {
    do {try await action()} catch {checks += 1;return};throw Failure.check("accepted " + label)
}
private let scope = try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:1)
private let matchKey = "01234567-89ab-4cde-8fab-0123456789ab"
private let weeklyKey = "01234567-89ab-4cde-8fab-0123456789ac"
private func effect(_ source:String) -> [String:Any] {
    ["source_match_operation_id":source,"opening_market_tick":4,"closing_market_tick":5,"opening_balance_minor_units":100,"closing_balance_minor_units":50,
     "entries":[["tick":5,"category":"wages","amount_minor_units":-200,"balance_minor_units":-100,"description":"Weekly wages"],
                ["tick":5,"category":"gate","amount_minor_units":150,"balance_minor_units":50,"description":"Friendly gate receipts"]],
     "transfer_budget_minor_units":1000,"wage_budget_minor_units":250,"weekly_payroll_minor_units":200,"wage_variance_minor_units":50,
     "chairman_warning":NSNull(),"computer_transfers":[]]
}
private func receipt(_ intent:WeeklyIntent,negative:Bool = false) throws -> Data {
    let nilValue: Any = NSNull()
    return try JSONSerialization.data(withJSONObject:["schema_version":1,"family":"career-weekly-accounts","account_id":1,"career_id":intent.careerID,"operation_id":intent.operationID,
        "intent_sha256":negative ? nilValue:intent.digest,"expected_version":negative ? nilValue:intent.expectedVersion,"result_version":negative ? nilValue:intent.expectedVersion + 1,
        "status":negative ? "not_observed":"completed","effect":negative ? nilValue:effect(intent.sourceMatchOperationID),"completed_at":negative ? nilValue:"2026-12-08T12:00:00.000001Z"],options:[.sortedKeys])
}
private func seed(_ directory:URL,career:Int,reportEffect:[String:Any]) throws -> NativeCommandAdmission {
    let admission = try NativeCommandAdmission(directory:directory,scope:scope)
    let intent = try MatchIntent(scope:scope,careerID:career,input:["operation_id":matchKey,"expected_version":3,"fixture_index":-4,"playback_mode":"full",
        "starting":Array(0...10),"bench":[11,12],"formation":"4-4-2-standard","tactics":[:],"individual_tactics":[:]])
    _ = try admission.beginMatch(intent);let lookup = try admission.beginMatchObservation()
    let raw = try JSONSerialization.data(withJSONObject:["schema_version":1,"family":"career-match","account_id":1,"career_id":career,"operation_id":matchKey,"intent_sha256":intent.digest,
        "expected_version":3,"result_version":4,"status":"completed","effect":reportEffect,"completed_at":"2026-12-08T12:00:00.000001Z"])
    try admission.acknowledgeMatch(admission.observeMatch(lookup,data:raw)) {};return admission
}
private final class Store: SessionSecretStore {
    var saved: SavedSession?
    func load(scope:String)->SavedSession?{saved};func save(_ value:SavedSession){saved = value};func clear(scope:String){saved = nil}
}
private final class TestProtocol: URLProtocol {
    static var handler: ((URLRequest)throws->(Int,[String:String],Data))!
    override class func canInit(with request:URLRequest)->Bool{true}
    override class func canonicalRequest(for request:URLRequest)->URLRequest{request}
    override func startLoading(){do{let(c,h,b)=try Self.handler(request);client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:c,httpVersion:"HTTP/1.1",headerFields:h)!,cacheStoragePolicy:.notAllowed);client?.urlProtocol(self,didLoad:b);client?.urlProtocolDidFinishLoading(self)}catch{client?.urlProtocol(self,didFailWithError:error)}}
    override func stopLoading(){}
}
private func requestBody(_ r:URLRequest)throws->Data {
    if let body=r.httpBody{return body};guard let s=r.httpBodyStream else{throw Failure.check("body")};s.open();defer{s.close()}
    var out=Data();var b=[UInt8](repeating:0,count:1024);while s.hasBytesAvailable{let n=s.read(&b,maxLength:b.count);guard n>=0 else{throw Failure.check("stream")};if n==0{break};out.append(contentsOf:b.prefix(n))};return out
}
private func envelope(_ o:[String:Any])throws->Data{try JSONSerialization.data(withJSONObject:["data":o,"meta":["request_id":"fixture"]])}
private final class Server {
    var posts=0;var receiptReads=0;var version=4;var intent:WeeklyIntent?;var lose=false;var negative=false;var bad=false;var failure=false;var post500=false;var onReceipt:(()->Void)?
    func handle(_ r:URLRequest)throws->(Int,[String:String],Data){
        let path=r.url!.path;let h=["Content-Type":"application/json"]
        if path.isEmpty || path=="/"{return(200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data())}
        if path=="/api/v1/auth/login"{return(200,h,try envelope(["authenticated":true]))}
        if path=="/api/v1/auth/me"{return(200,h,try envelope(["id":1,"email":"fixture@example.test","role":"player","account_state":"active"]))}
        if path=="/api/v1/careers/7"{return(200,h,try envelope(["career":["id":7,"version":version],"state":[:]]))}
        if path=="/api/v1/careers/7/matches/\(matchKey)/weekly-accounts",r.httpMethod=="POST"{
            posts+=1;try check(r.value(forHTTPHeaderField:"X-XSRF-TOKEN")=="token%3D","once-decoded private CSRF")
            intent=try WeeklyIntent(scope:scope,careerID:7,sourceMatchOperationID:matchKey,inputJSON:requestBody(r));version=5
            if lose{throw URLError(.networkConnectionLost)};if post500{return(500,h,Data("{\"error\":{\"code\":\"weekly_accounts_unavailable\",\"message\":\"Unavailable\"}}".utf8))}
            return(200,h,try envelope(MatchJSON.parse(receipt(intent!))))
        }
        if let intent,path=="/api/v1/careers/7/matches/\(matchKey)/weekly-accounts/\(intent.operationID)"{
            receiptReads+=1;onReceipt?();if failure{return(503,h,Data("{\"error\":{\"code\":\"weekly_accounts_unavailable\",\"message\":\"Unavailable\"}}".utf8))}
            var o=try MatchJSON.parse(receipt(intent,negative:negative));if bad{o["intent_sha256"]=String(repeating:"0",count:64)};return(200,h,try envelope(o))
        };throw Failure.check("unexpected route")
    }
}
private func request(_ action:CareerWeeklyAction,epoch:Int,token:String?=nil,extra:[String:Any]=[:])throws->CareerWeeklyBridgeRequest{
    var o:[String:Any]=["version":1,"binding":"view","action":action.rawValue,"accountID":1,"epoch":epoch,"careerID":7]
    if action == .begin{o["expected_version"]=4};if let token{o["confirmationID"]=token};o.merge(extra,uniquingKeysWith:{$1});return try CareerWeeklyBridgeRequest(body:o,binding:"view")
}
@main struct WeeklyBridgeTests {
    static func main()async throws{
        let fixtures=URL(fileURLWithPath:CommandLine.arguments.last!);let vectors=try MatchJSON.parse(Data(contentsOf:fixtures));let reportEffect=(vectors["cases"] as! [[String:Any]])[0]["effect"] as! [String:Any]
        if CommandLine.arguments.count>2,CommandLine.arguments[1]=="--child"{
            let root=URL(fileURLWithPath:CommandLine.arguments[2]);let boundary=CommandLine.arguments[3];let admission=try seed(root,career:7,reportEffect:reportEffect)
            let intent=try WeeklyIntent(scope:scope,careerID:7,sourceMatchOperationID:matchKey,input:["operation_id":weeklyKey,"expected_version":4]);_=try admission.beginWeekly(intent)
            let lookup=try admission.beginWeeklyObservation();let observation=try admission.observeWeekly(lookup,data:receipt(intent))
            if boundary=="stage"{var calls=0;try admission.acknowledgeWeekly(observation){calls+=1;if calls==2{kill(getpid(),SIGKILL)}}}
            else{
                let journal=try WeeklyJournal(root:root,scope:scope);let lookup=try journal.beginObservation();let candidate=try journal.observe(lookup,receiptData:receipt(intent))
                let store=try NativeWeeklyContinuation(directory:root,scope:scope,careerID:7,retainedSourceMatchOperationID:matchKey)
                try journal.acknowledge(candidate){try store.stage(intent:intent,observation:candidate)}
                if boundary=="witness"{_=try store.witness(journal.snapshot()!)};kill(getpid(),SIGKILL)
            };fatalError("child did not die")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer{try? FileManager.default.removeItem(at:root)}
        func environment(_ name:String,earned:Bool=true)async throws->(Server,NativeSessionBroker,NativeWeeklyController,NativeLoadAccess,NativeCommandAdmission,URL){
            let at=root.appendingPathComponent(name)
            let admission=try earned ? seed(at,career:7,reportEffect:reportEffect):NativeCommandAdmission(directory:at,scope:scope)
            let server=Server();TestProtocol.handler=server.handle
            let config=try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session")
            let broker=NativeSessionBroker(configuration:config,http:SessionHTTPClient(configuration:config,protocolClasses:[TestProtocol.self]),store:Store())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"));let epoch=await broker.status().epoch
            return(server,broker,NativeWeeklyController(broker:broker,directory:at,operationID:{weeklyKey}),try NativeLoadAccess(accountID:1,epoch:epoch,viewID:"view-1",fences:[NativeLoadFence()]),admission,at)
        }
        for staged in [false,true]{
            let(server,broker,_,access,admission,directory)=try await environment(staged ? "staged-match":"lost-match",earned:false)
            let intent=try MatchIntent(scope:scope,careerID:7,input:["operation_id":matchKey,"expected_version":3,"fixture_index":-4,"playback_mode":"full",
                "starting":Array(0...10),"bench":[11],"formation":"4-4-2-standard"])
            _=try admission.beginMatch(intent)
            if staged{
                let lookup=try admission.beginMatchObservation()
                let data=try JSONSerialization.data(withJSONObject:["schema_version":1,"family":"career-match","account_id":1,"career_id":7,"operation_id":matchKey,
                    "intent_sha256":intent.digest,"expected_version":3,"result_version":4,"status":"completed","effect":reportEffect,"completed_at":"2026-12-08T12:00:00.000001Z"])
                let observation=try admission.observeMatch(lookup,data:data);var validations=0
                try await rejects("simulate revoked view after match source staging"){
                    try admission.acknowledgeMatch(observation){validations+=1;if validations==2{throw JournalFailure.staleReceipt}}
                }
                try check(try admission.journeySource(careerID:7)?.phase == .staged,"regression really has staged-only source")
            }
            let weekly=NativeWeeklyController(broker:broker,directory:directory,operationID:{fatalError("weekly status must not mint")})
            let weeklyStatus=try await weekly.perform(request(.status,epoch:access.epoch),access:access)
            try check(weeklyStatus.object["phase"] as? String=="empty" && weeklyStatus.object["canResume"] as? Bool==false,"unearned weekly stage cannot hide original match recovery")
            let match=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{fatalError("match status must not mint")})
            let matchRequest=try CareerMatchBridgeRequest(body:["version":1,"binding":"view","action":"careerMatchStatus","accountID":1,"epoch":access.epoch,"careerID":7],binding:"view")
            let matchStatus=try await match.perform(matchRequest,access:access)
            try check(matchStatus.object["phase"] as? String=="unknown" && matchStatus.object["canCheckReceipt"] as? Bool==true,"fresh match owner still exposes Check recovery")
            try check(server.posts==0 && (try admission.weeklySnapshot())==nil,"status chain mints no UUID, writes no weekly intent and submits no POST")
        }
        let(normal,broker,owner,access,admission,at)=try await environment("normal")
        let sourceFile=at.appendingPathComponent("journey-cycle-v1-"+scope.storageKey+"-7-"+journalSHA256(Data(matchKey.utf8))+".json")
        var oldEnvelope=try MatchJSON.parse(Data(contentsOf:sourceFile));let oldPayload=Data(base64Encoded:oldEnvelope["payload"] as! String)!
        var oldObject=try MatchJSON.parse(oldPayload);oldObject["schema"]=1;oldObject.removeValue(forKey:"weekly")
        let legacyPayload=try JSONSerialization.data(withJSONObject:oldObject,options:[.sortedKeys]);oldEnvelope["payload"]=legacyPayload.base64EncodedString();oldEnvelope["checksum"]=journalSHA256(legacyPayload)
        try JSONSerialization.data(withJSONObject:oldEnvelope,options:[.sortedKeys]).write(to:sourceFile)
        try check(try admission.journeySource(careerID:7)?.phase == .due,"existing schema1 witnessed source remains valid")
        let status=try await owner.perform(request(.status,epoch:access.epoch),access:access);try check(status.object["phase"] as? String=="due" && normal.posts==0,"status inspects witnessed source, never submits")
        for extra:[String:Any] in [["operation_id":weeklyKey],["source_match_operation_id":matchKey],["expected_version":true],["expected_version":4.5],["expected_version":"4"],["url":"/economy"]]{
            try await rejects("strict request before intent"){_=try request(.begin,epoch:access.epoch,extra:extra)}
        }
        let begin=try await owner.perform(request(.begin,epoch:access.epoch),access:access)
        try check(begin.object["phase"] as? String=="confirmed" && begin.object.keys.count==8 && normal.posts==1,"positive original receipt plus latest lookup one-action ack")
        try check(try admission.journeySource(careerID:7)?.phase == .settled,"match due clears ONLY after actual weekly ack witness")
        let resumed=try await owner.perform(request(.resume,epoch:access.epoch),access:access);let result=resumed.object["result"] as! [String:Any]
        try check(result["resultingVersion"] as? Int==5 && (result["accounts"] as! [String:Any]).keys.count==12,"weekly stage version owns resumed ledger, not old match4")
        let restored=NativeWeeklyController(broker:broker,directory:at,operationID:{fatalError("restored must not mint")})
        _=try await restored.perform(request(.resume,epoch:access.epoch),access:access);try check(normal.posts==1,"new owner resume is free")
        try await rejects("settled source cannot charge again"){_=try await owner.perform(request(.begin,epoch:access.epoch),access:access)}
        let c=await broker.configuration
        for method in ["GET","POST","PATCH"]{try await rejects("generic route remains blocked"){_=try c.apiURL(path:"/careers/7/matches/\(matchKey)/weekly-accounts",method:method)}}

        let(lost,lostBroker,lostOwner,lostAccess,lostAdmission,lostAt)=try await environment("lost");lost.lose=true
        let unknown=try await lostOwner.perform(request(.begin,epoch:lostAccess.epoch),access:lostAccess)
        try check(unknown.object["phase"] as? String=="unknown" && lost.receiptReads==0,"lost POST has no auto-ack authority")
        try check(try lostAdmission.journeySource(careerID:7)?.phase == .due,"unknown weekly does not settle match source")
        try await rejects("unknown weekly blocks actual load preparation"){
            _=try await LoadJournal(directory:lostAt,scope:scope,admission:lostAdmission).prepare(LoadIntent(scope:scope,careerID:7,idempotencyKey:weeklyKey))
        }
        try await rejects("unknown weekly blocks other career match"){
            _=try lostAdmission.beginMatch(MatchIntent(scope:scope,careerID:8,input:["operation_id":weeklyKey,"expected_version":1,"fixture_index":-4,"playback_mode":"full","starting":Array(0...10),"bench":[11],"formation":"4-4-2-standard"]))
        }
        lost.negative=true;try await rejects("negative receipt stays pending"){_=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)};lost.negative=false
        let candidate=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess);let old=candidate.object["confirmationID"] as! String
        lost.failure=true;try await rejects("failed later lookup invalidates old token"){_=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)}
        try await rejects("old token cannot ack"){_=try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:old),access:lostAccess)};lost.failure=false
        let fresh=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)
        _=try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:fresh.object["confirmationID"] as? String),access:lostAccess)
        _=try await NativeWeeklyController(broker:lostBroker,directory:lostAt,operationID:{fatalError("no retry")}).perform(request(.resume,epoch:lostAccess.epoch),access:lostAccess)
        let lostStatus=await lostBroker.status()
        try check(lost.posts==1 && !lostStatus.uncertainAuthentication,"manual recovery no second debit or auth uncertainty")

        let(error,errorBroker,errorOwner,errorAccess,_,_)=try await environment("500");error.post500=true
        let rejected=try await errorOwner.perform(request(.begin,epoch:errorAccess.epoch),access:errorAccess)
        let errorStatus=await errorBroker.status()
        try check(rejected.object["phase"] as? String=="unknown" && error.receiptReads==0 && !errorStatus.uncertainAuthentication,"POST500 retains domain unknown")

        let(cancelled,_,cancelOwner,cancelAccess,cancelAdmission,_)=try await environment("cancelled")
        let fence=NativeLoadFence();let cancelView=try NativeLoadAccess(accountID:1,epoch:cancelAccess.epoch,viewID:"cancel-view",fences:[fence])
        cancelled.onReceipt={fence.invalidate()}
        try await rejects("lost view during receipt cannot acknowledge financial outcome"){_=try await cancelOwner.perform(request(.begin,epoch:cancelAccess.epoch),access:cancelView)}
        try check(cancelled.posts==1 && (try cancelAdmission.journeySource(careerID:7)?.phase) == .due,"cancelled positive action keeps pending weekly and due source")

        let(blocked,_,blockedOwner,blockedAccess,blockedAdmission,blockedAt)=try await environment("pending-load")
        _=try await LoadJournal(directory:blockedAt,scope:scope,admission:blockedAdmission).prepare(LoadIntent(scope:scope,careerID:7,idempotencyKey:weeklyKey))
        let unavailable=try await blockedOwner.perform(request(.status,epoch:blockedAccess.epoch),access:blockedAccess)
        try check(unavailable.object["phase"] as? String=="empty" && unavailable.object["canResume"] as? Bool==false,"unresolved other family exposes its recovery instead of historical weekly status")
        try await rejects("pending load prevents weekly dispatch"){_=try await blockedOwner.perform(request(.begin,epoch:blockedAccess.epoch),access:blockedAccess)}
        try check(blocked.posts==0 && (try blockedAdmission.weeklySnapshot()) == nil,"cross-family denial persists no weekly intent or POST")

        let multiRoot=root.appendingPathComponent("careers");let multi=try seed(multiRoot,career:7,reportEffect:reportEffect)
        _=try seed(multiRoot,career:8,reportEffect:reportEffect)
        func settle(_ career:Int,_ operation:String)throws->WeeklyIntent{
            let intent=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:matchKey,input:["operation_id":operation,"expected_version":4])
            _=try multi.beginWeekly(intent);let lookup=try multi.beginWeeklyObservation();let observed=try multi.observeWeekly(lookup,data:receipt(intent));try multi.acknowledgeWeekly(observed){};return intent
        }
        let a=try settle(7,weeklyKey);let retainedA=try multi.weeklySource(careerID:7)!
        let b=try settle(8,"01234567-89ab-4cde-8fab-0123456789ad")
        try check(try multi.weeklySnapshot()?.intent == b,"global weekly journal can move to another career after durable witness")
        try check(try multi.weeklySource(careerID:7)==retainedA && retainedA.intent==a,"A immutable accounts remain after B replaces account journal")
        try check(try multi.journeySource(careerID:7)?.weekly?.resultVersion==5,"A latest checkpoint is weekly5, not historical match4")

        let narrow=try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session",maximumReplyBytes:1024)
        let client=SessionHTTPClient(configuration:narrow,protocolClasses:[TestProtocol.self]);defer{client.close()}
        let budgetRequest=URLRequest(url:URL(string:"https://fixture.invalid/budget")!)
        TestProtocol.handler={_ in(200,["Content-Type":"application/json"],Data(repeating:32,count:2048))}
        try await rejects("generic configured stream budget unchanged"){_=try await client.send(budgetRequest)}
        let weeklyBytes=try await client.send(budgetRequest,budget:.nativeWeeklyAccounts)
        try check(weeklyBytes.data.count==2048,"only explicit weekly purpose receives larger stream budget")
        TestProtocol.handler={_ in(200,["Content-Type":"application/json","Content-Length":String(16*1024*1024+1)],Data([32]))}
        try await rejects("weekly declared reply cannot exceed16MiB"){_=try await client.send(budgetRequest,budget:.nativeWeeklyAccounts)}
        try check(try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session").maximumReplyBytes==8*1024*1024,"generic default remains8MiB")
        // JSONEncoder uses withoutEscapingSlashes for both envelopes, so two base64 expansions are bounded exactly.
        let maximumPayload=4*((16*1024*1024+2)/3)+16384
        let maximumEnvelope=4*((maximumPayload+2)/3)+1024
        try check(maximumEnvelope<32*1024*1024,"explicit32MiB file covers16MiB receipt plus conservative metadata and nested base64")
        let largeRoot=root.appendingPathComponent("large-retained");let largeAdmission=try seed(largeRoot,career:7,reportEffect:reportEffect)
        let largeIntent=try WeeklyIntent(scope:scope,careerID:7,sourceMatchOperationID:matchKey,input:["operation_id":weeklyKey,"expected_version":4])
        _=try largeAdmission.beginWeekly(largeIntent);let largeLookup=try largeAdmission.beginWeeklyObservation()
        var largeReceipt=try receipt(largeIntent);largeReceipt.removeLast();largeReceipt.append(Data(repeating:32,count:512*1024));largeReceipt.append(125)
        let largeCandidate=try largeAdmission.observeWeekly(largeLookup,data:largeReceipt);try largeAdmission.acknowledgeWeekly(largeCandidate){}
        try check(try largeAdmission.weeklySource(careerID:7)?.receipt.rawJSON.count == largeReceipt.count,"actual per-career receipt larger than match256KiB survives stage/ack/restore")

        for boundary in ["stage","ack","witness"]{
            let directory=root.appendingPathComponent("crash-"+boundary);let p=Process();p.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);p.arguments=["--child",directory.path,boundary,fixtures.path];p.standardOutput=Pipe();p.standardError=Pipe();try p.run();p.waitUntilExit()
            try check(p.terminationReason == .uncaughtSignal && p.terminationStatus==SIGKILL,"actual weekly \(boundary) crash")
            let restored=try NativeCommandAdmission(directory:directory,scope:scope)
            let retained=try restored.weeklySource(careerID:7)!
            let source=try restored.journeySource(careerID:7)!
            if boundary=="stage"{try check(retained.phase == .staged && source.phase == .due,"staging before weekly ack never marks settled")}
            else{try check(retained.phase == .acknowledged && source.phase == .settled,"local exact durable ack repairs witness then settled");try check(try restored.weeklySource(careerID:7)==retained,"weekly local repair idempotent")}
        }
        print("Native weekly bridge: \(checks) checks PASS; URLProtocol, private files, SIGKILL; no actual HTTP/Keychain/UI claim")
    }
}
