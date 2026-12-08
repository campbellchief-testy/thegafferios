import Foundation
import Darwin

private var fixture:[String:Any]=[:]
private var checks=0
private enum Failure:Error{case check(String)}
private func check(_ value:Bool,_ label:String)throws{checks+=1;if !value{throw Failure.check(label)}}
private func rejects(_ label:String,_ action:()async throws->Void)async throws{do{try await action()}catch{checks+=1;return};throw Failure.check("accepted "+label)}
private var account:Int{fixture["account_id"] as! Int}
private var career:Int{fixture["career_id"] as! Int}
private var scope:JournalScope{try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account)}
private var stages:[String:[String:Any]]{fixture["stages"] as! [String:[String:Any]]}
private func raw(_ object:Any)throws->Data{try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.withoutEscapingSlashes])}
private func command(_ stage:Int)->[String:Any]{stages[String(stage)]!["command"] as! [String:Any]}
private func decisionIntent(_ stage:Int)throws->DecisionIntent{
    try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:(fixture["match_receipt"] as! [String:Any])["operation_id"] as! String,input:command(stage))
}
// In-memory metadata rebinding only for filesystem career-isolation tests; original fixture stays untouched.
private func reboundCareer(_ id:Int)throws->[String:Any]{
    var f=fixture;f["career_id"]=id;var m=f["match_receipt"] as! [String:Any]
    m["career_id"]=id;m["intent_sha256"]=try MatchIntent(scope:scope,careerID:id,input:f["match_input"] as! [String:Any]).digest;f["match_receipt"]=m
    var values=stages
    for n in 4...7{
        var row=values[String(n)]!;var r=row["receipt"] as! [String:Any];r["career_id"]=id
        if n==4{r["intent_sha256"]=try WeeklyIntent(scope:scope,careerID:id,sourceMatchOperationID:m["operation_id"] as! String,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!]).digest}
        else{r["intent_sha256"]=try DecisionIntent(scope:scope,careerID:id,sourceMatchOperationID:m["operation_id"] as! String,input:row["command"] as! [String:Any]).digest}
        row["receipt"]=r;values[String(n)]=row
    };f["stages"]=values;return f
}
private func seed(_ directory:URL,publishWeekly:Bool=true)throws->NativeCommandAdmission{
    let admission=try NativeCommandAdmission(directory:directory,scope:scope)
    let match=try MatchIntent(scope:scope,careerID:career,input:fixture["match_input"] as! [String:Any])
    let matchReceipt=fixture["match_receipt"] as! [String:Any]
    try check(match.digest==matchReceipt["intent_sha256"] as? String,"fixture match command matches receipt digest (actual original or explicitly rebound B)")
    _=try admission.beginMatch(match);let ml=try admission.beginMatchObservation();try admission.acknowledgeMatch(admission.observeMatch(ml,data:raw(matchReceipt))){}
    if !publishWeekly{return admission}
    let wr=stages["4"]!["receipt"] as! [String:Any]
    let weekly=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:match.operationID,input:["operation_id":wr["operation_id"]!,"expected_version":wr["expected_version"]!])
    _=try admission.beginWeekly(weekly);let wl=try admission.beginWeeklyObservation();try admission.acknowledgeWeekly(admission.observeWeekly(wl,data:raw(wr))){}
    return admission
}
private final class Store:SessionSecretStore{
    var saved:SavedSession?;func load(scope:String)->SavedSession?{saved};func save(_ value:SavedSession){saved=value};func clear(scope:String){saved=nil}
}
private final class TestProtocol:URLProtocol{
    static var handler:((URLRequest)throws->(Int,[String:String],Data))!
    override class func canInit(with request:URLRequest)->Bool{true};override class func canonicalRequest(for request:URLRequest)->URLRequest{request}
    override func startLoading(){do{let(c,h,b)=try Self.handler(request);client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:c,httpVersion:"HTTP/1.1",headerFields:h)!,cacheStoragePolicy:.notAllowed);client?.urlProtocol(self,didLoad:b);client?.urlProtocolDidFinishLoading(self)}catch{client?.urlProtocol(self,didFailWithError:error)}}
    override func stopLoading(){}
}
private func body(_ r:URLRequest)throws->Data{
    if let d=r.httpBody{return d};guard let s=r.httpBodyStream else{throw Failure.check("body")};s.open();defer{s.close()};var out=Data();var b=[UInt8](repeating:0,count:1024)
    while s.hasBytesAvailable{let n=s.read(&b,maxLength:b.count);guard n>=0 else{throw Failure.check("stream")};if n==0{break};out.append(contentsOf:b.prefix(n))};return out
}
private func envelope(_ o:[String:Any])throws->Data{try raw(["data":o,"meta":["request_id":"fixture"]])}
private final class Server{
    var stage=4;var posts=0;var receiptReads=0;var lose=false;var beforeForward=false;var post500=false;var failReceipt=false;var badReceipt=false
    var onProjection:(()->Void)?;var onReceipt:(()->Void)?;var economyOverride:[String:Any]?;var livingOverride:[String:Any]?
    var path:String{"/api/v1/careers/\(career)"}
    var source:String{(fixture["match_receipt"] as! [String:Any])["operation_id"] as! String}
    func handle(_ r:URLRequest)throws->(Int,[String:String],Data){
        let p=r.url!.path;let h=["Content-Type":"application/json"]
        if p.isEmpty || p=="/"{return(200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data())}
        if p=="/api/v1/auth/login"{return(200,h,try envelope(["authenticated":true]))}
        if p=="/api/v1/auth/me"{return(200,h,try envelope(["id":account,"email":"fixture@example.test","role":"player","account_state":"active"]))}
        if p==path{return(200,h,try envelope(["career":["id":career,"version":stage],"state":[:]]))}
        if p==path+"/economy"{onProjection?();return(200,h,try envelope(economyOverride ?? stages[String(stage)]!["economy"] as! [String:Any]))}
        if p==path+"/living-career"{return(200,h,try envelope(livingOverride ?? stages[String(stage)]!["living"] as! [String:Any]))}
        if p==path+"/matches/"+source+"/club-decisions",r.httpMethod=="POST"{
            posts+=1;try check(r.value(forHTTPHeaderField:"X-XSRF-TOKEN")=="token%3D","private once-decoded CSRF")
            let o=try MatchJSON.parse(body(r));let next=stage+1
            guard next<=7 else{throw Failure.check("unexpected repeated decision")}
            try check(try raw(o)==DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:source,input:command(next)).submissionJSON,"exact explicit actual FIX-J02 offer/academy command")
            if beforeForward{throw URLError(.networkConnectionLost)};stage=next
            if lose{throw URLError(.networkConnectionLost)};if post500{return(500,h,Data("{\"error\":{\"code\":\"club_decision_unavailable\",\"message\":\"Unavailable\"}}".utf8))}
            return(200,h,try envelope(stages[String(stage)]!["receipt"] as! [String:Any]))
        }
        if p.hasPrefix(path+"/matches/"+source+"/club-decisions/"){
            receiptReads+=1;onReceipt?();if failReceipt{return(503,h,Data("{\"error\":{\"code\":\"club_decision_unavailable\",\"message\":\"Unavailable\"}}".utf8))}
            let operation=r.url!.lastPathComponent
            guard let s=(5...7).first(where:{command($0)["operation_id"] as? String==operation})else{throw Failure.check("unknown operation")}
            if stage<s{
                return(200,h,try envelope(["schema_version":1,"family":"career-club-decision","account_id":account,"career_id":career,"operation_id":operation,
                    "intent_sha256":NSNull(),"expected_version":NSNull(),"result_version":NSNull(),"status":"not_observed","effect":NSNull(),"completed_at":NSNull()]))
            }
            var receipt=stages[String(s)]!["receipt"] as! [String:Any];if badReceipt{receipt["intent_sha256"]=String(repeating:"0",count:64)};return(200,h,try envelope(receipt))
        };throw Failure.check("unexpected route")
    }
}
private func request(_ action:CareerDecisionAction,epoch:Int,stage:Int=5,token:String?=nil,extra:[String:Any]=[:])throws->CareerDecisionBridgeRequest{
    var o:[String:Any]=["version":1,"binding":"view","action":action.rawValue,"accountID":account,"epoch":epoch,"careerID":career]
    if action == .begin{var c=command(stage);c.removeValue(forKey:"operation_id");c.removeValue(forKey:"weekly_operation_id");c["decisionAction"]=c.removeValue(forKey:"action");o.merge(c,uniquingKeysWith:{$1})}
    if let token{o["confirmationID"]=token};o.merge(extra,uniquingKeysWith:{$1});return try CareerDecisionBridgeRequest(body:o,binding:"view")
}
@main struct DecisionBridgeTests{
    static func main()async throws{
        let fixtureURL=URL(fileURLWithPath:CommandLine.arguments.last!);fixture=try MatchJSON.parse(Data(contentsOf:fixtureURL))
        if CommandLine.arguments.count>2,CommandLine.arguments[1]=="--child"{
            let directory=URL(fileURLWithPath:CommandLine.arguments[2]);let boundary=CommandLine.arguments[3];let admission=try seed(directory);let intent=try decisionIntent(5)
            _=try admission.beginDecision(intent);let lookup=try admission.beginDecisionObservation();let observation=try admission.observeDecision(lookup,data:raw(stages["5"]!["receipt"]!))
            if boundary=="stage"{var calls=0;try admission.acknowledgeDecision(observation){calls+=1;if calls==2{kill(getpid(),SIGKILL)}}}
            else if boundary=="index"{try admission.acknowledgeDecision(observation){};kill(getpid(),SIGKILL)}
            else{
                let journal=try DecisionJournal(root:directory,scope:scope);let lookup=try journal.beginObservation();let candidate=try journal.observe(lookup,receiptData:raw(stages["5"]!["receipt"]!))
                let store=try NativeDecisionContinuation(directory:directory,scope:scope,careerID:career)
                try journal.acknowledge(candidate){try store.stage(intent:intent,observation:candidate)}
                if boundary=="witness"{_=try store.witness(journal.snapshot()!)};kill(getpid(),SIGKILL)
            };fatalError("child did not die")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer{try? FileManager.default.removeItem(at:root)}
        func environment(_ name:String)async throws->(Server,NativeSessionBroker,NativeDecisionController,NativeLoadAccess,NativeCommandAdmission,URL){
            let at=root.appendingPathComponent(name);let admission=try seed(at);let server=Server();TestProtocol.handler=server.handle
            let config=try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session")
            let broker=NativeSessionBroker(configuration:config,http:SessionHTTPClient(configuration:config,protocolClasses:[TestProtocol.self]),store:Store())
            _=try await broker.perform(.bootstrap);_=try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"));let epoch=await broker.status().epoch
            var next=5;let owner=NativeDecisionController(broker:broker,directory:at,operationID:{defer{next+=1};return command(next)["operation_id"] as! String})
            return(server,broker,owner,try NativeLoadAccess(accountID:account,epoch:epoch,viewID:"view-1",fences:[NativeLoadFence()]),admission,at)
        }
        let(server,broker,owner,access,admission,at)=try await environment("normal")
        let due=try await owner.perform(request(.status,epoch:access.epoch),access:access);try check(due.object["phase"] as? String=="due" && server.posts==0,"actual pending targets only, status no POST")
        for stage in 5...7{
            let began=try await owner.perform(request(.begin,epoch:access.epoch,stage:stage),access:access)
            try check(began.object["phase"] as? String=="confirmed" && began.object.keys.count==8,"actual saved business outcome confirms, including rejected renewal")
            let resumed=try await owner.perform(request(.resume,epoch:access.epoch),access:access);let result=resumed.object["result"] as! [String:Any];let effect=result["decision"] as! [String:Any]
            try check(result["resultingVersion"] as? Int==stage && effect.keys.count==17,"latest decision checkpoint resumes instead of old weekly4/match3")
            if stage==5{try check((effect["contract_outcome"] as! [String:Any])["status"] as? String=="rejected" && server.posts==1,"rejection displayed without implicit offer retry")}
            if stage==7{try check(effect["expired_contract_count"] as? Int==0 && effect["pending_academy_review_count"] as? Int==0,"real FIX-J02 resolved queues allow saved Office7")}
        }
        let restored=NativeDecisionController(broker:broker,directory:at,operationID:{fatalError("restore cannot mint")})
        _=try await restored.perform(request(.resume,epoch:access.epoch),access:access);try check(server.posts==3,"fresh owner continues saved outcome free")
        let history=try NativeDecisionContinuation(directory:at,scope:scope,careerID:career)
        try check(try history.operation(command(5)["operation_id"] as! String)?.receipt.effect?.contractOutcome?.status=="rejected","prior rejected receipt retained after agreed and academy outcomes")
        try check(try admission.decisionSource(careerID:career)?.intent==decisionIntent(7),"per-career latest points to final immutable outcome")
        for extra:[String:Any] in [["operation_id":"x"],["weekly_operation_id":"x"],["source_match_operation_id":"x"],["expected_version":true],["player_key":-1],["years":6],["signing_fee_minor_units":-1],["trialist_key":"extra"]]{
            try await rejects("strict typed begin before journal"){_=try request(.begin,epoch:access.epoch,extra:extra)}
        }
        let config=await broker.configuration
        for method in ["GET","POST","PATCH"]{try await rejects("no generic decision proxy"){_=try config.apiURL(path:"/careers/\(career)/matches/00000000-0000-0000-0000-000000000000/club-decisions",method:method)}}

        let(bad,badBroker,_,badAccess,badAdmission,badAt)=try await environment("bad-targets")
        var mints=0;let guarded=NativeDecisionController(broker:badBroker,directory:badAt,operationID:{mints+=1;return command(5)["operation_id"] as! String})
        let target=command(5)["player_key"] as! Int
        for field in ["is_owned","age","expired","numeric-bool"]{
            var economy=stages["4"]!["economy"] as! [String:Any];var rows=economy["squad_contracts"] as! [[String:Any]];let i=rows.firstIndex{$0["selection_key"] as? Int==target}!
            if field=="is_owned"{rows[i]["is_owned"]=false}
            if field=="age"{rows[i]["age"]=17}
            if field=="expired"{rows[i]["renewal"]=["expired":false]}
            if field=="numeric-bool"{rows[i]["is_owned"]=1}
            economy["squad_contracts"]=rows;bad.economyOverride=economy
            try await rejects("current own expired senior preflight \(field)"){_=try await guarded.perform(request(.begin,epoch:badAccess.epoch),access:badAccess)}
        }
        bad.economyOverride=nil
        var living=stages["4"]!["living"] as! [String:Any];var youth=living["youth"] as! [String:Any];var trialists=youth["trialists"] as! [[String:Any]];trialists[0]["trial_matches_remaining"]=0;youth["trialists"]=trialists;living["youth"]=youth;bad.livingOverride=living
        try await rejects("retain requires remaining trial match before intent"){_=try await guarded.perform(request(.begin,epoch:badAccess.epoch,stage:7,extra:["expected_version":4]),access:badAccess)}
        bad.livingOverride=nil
        try await rejects("stale UI version never rewritten"){_=try await guarded.perform(request(.begin,epoch:badAccess.epoch,extra:["expected_version":3]),access:badAccess)}
        try check(mints==0 && bad.posts==0 && (try badAdmission.decisionSnapshot())==nil,"invalid target/version creates no UUID, journal or POST")

        for pendingFamily in ["match","staged-weekly"]{
            let directory=root.appendingPathComponent("recover-"+pendingFamily)
            let pending:NativeCommandAdmission
            if pendingFamily=="match"{
                pending=try NativeCommandAdmission(directory:directory,scope:scope);_=try pending.beginMatch(MatchIntent(scope:scope,careerID:career,input:fixture["match_input"] as! [String:Any]))
            }else{
                pending=try seed(directory,publishWeekly:false);let r=stages["4"]!["receipt"] as! [String:Any]
                let intent=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:(fixture["match_receipt"] as! [String:Any])["operation_id"] as! String,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
                _=try pending.beginWeekly(intent);let lookup=try pending.beginWeeklyObservation();let observed=try pending.observeWeekly(lookup,data:raw(r));var n=0
                try await rejects("stage weekly but do not acknowledge"){try pending.acknowledgeWeekly(observed){n+=1;if n==2{throw JournalFailure.staleReceipt}}}
            }
            let decision=NativeDecisionController(broker:badBroker,directory:directory,operationID:{fatalError("status never mints")})
            let d=try await decision.perform(request(.status,epoch:badAccess.epoch),access:badAccess)
            try check(d.object["phase"] as? String=="empty","unearned Decision status cannot mask \(pendingFamily) recovery")
            if pendingFamily=="match"{
                let match=NativeFirstFriendlyController(broker:badBroker,directory:directory,operationID:{fatalError("no mint")})
                let r=try CareerMatchBridgeRequest(body:["version":1,"binding":"view","action":"careerMatchStatus","accountID":account,"epoch":badAccess.epoch,"careerID":career],binding:"view")
                try check(try await match.perform(r,access:badAccess).object["phase"] as? String=="unknown","original match Check remains reachable")
            }else{
                let weekly=NativeWeeklyController(broker:badBroker,directory:directory,operationID:{fatalError("no mint")})
                let r=try CareerWeeklyBridgeRequest(body:["version":1,"binding":"view","action":"careerWeeklyStatus","accountID":account,"epoch":badAccess.epoch,"careerID":career],binding:"view")
                try check(try await weekly.perform(r,access:badAccess).object["phase"] as? String=="unknown","original staged weekly Check remains reachable")
            }
            try check(bad.posts==0 && (try pending.decisionSnapshot())==nil,"recovery chain creates no decision intent or POST")
        }

        let(lost,lostBroker,lostOwner,lostAccess,lostAdmission,lostAt)=try await environment("lost");lost.lose=true
        let unknown=try await lostOwner.perform(request(.begin,epoch:lostAccess.epoch),access:lostAccess)
        try check(unknown.object["phase"] as? String=="unknown" && lost.receiptReads==0,"lost reply has no normal action authority")
        try await rejects("pending decision blocks load"){_=try await LoadJournal(directory:lostAt,scope:scope,admission:lostAdmission).prepare(LoadIntent(scope:scope,careerID:career,idempotencyKey:command(6)["operation_id"] as! String))}
        try await rejects("pending decision blocks other career match"){var body=fixture["match_input"] as! [String:Any];body["operation_id"]=command(6)["operation_id"];_=try lostAdmission.beginMatch(MatchIntent(scope:scope,careerID:career+1,input:body))}
        try await rejects("pending decision blocks other weekly"){let prior=try decisionIntent(5);_=try lostAdmission.beginWeekly(WeeklyIntent(scope:scope,careerID:career+1,sourceMatchOperationID:prior.sourceMatchOperationID,input:["operation_id":prior.operationID,"expected_version":4]))}
        let checked=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess);let token=checked.object["confirmationID"] as! String
        lost.failReceipt=true;try await rejects("new failed observation invalidates token"){_=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)}
        try await rejects("old confirmation cannot ack"){_=try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:token),access:lostAccess)};lost.failReceipt=false
        let fresh=try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)
        _=try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:fresh.object["confirmationID"] as? String),access:lostAccess)
        _=try await NativeDecisionController(broker:lostBroker,directory:lostAt,operationID:{fatalError("no resend")}).perform(request(.resume,epoch:lostAccess.epoch),access:lostAccess)
        try check(lost.posts==1,"manual recovery exactly one logical POST")

        let beforeRoot=root.appendingPathComponent("previous-index");let previous=try seed(beforeRoot)
        func observed(_ stage:Int)throws->DecisionObservation{_=try previous.beginDecision(decisionIntent(stage));let l=try previous.beginDecisionObservation();return try previous.observeDecision(l,data:raw(stages[String(stage)]!["receipt"]!))}
        try previous.acknowledgeDecision(observed(5)){};let acknowledgedFive=try previous.decisionSource(careerID:career)!
        let six=try observed(6);var validations=0
        try await rejects("view revoked after new outcome stage"){try previous.acknowledgeDecision(six){validations+=1;if validations==2{throw JournalFailure.staleReceipt}}}
        try check(try previous.decisionSource(careerID:career)==acknowledgedFive && previous.decisionSnapshot()?.acknowledged==false,"staging newer offer preserves previous latest acknowledged outcome")
        let renewedLookup=try previous.beginDecisionObservation();let renewed=try previous.observeDecision(renewedLookup,data:raw(stages["6"]!["receipt"]!));try previous.acknowledgeDecision(renewed){}
        try check(try previous.decisionSource(careerID:career)?.intent.expectedVersion==5,"only actual new acknowledgement publishes latest6")

        let switchRoot=root.appendingPathComponent("career-switch");let switching=try seed(switchRoot)
        func acknowledgeFive(_ owner:NativeCommandAdmission)throws{
            _=try owner.beginDecision(decisionIntent(5));let l=try owner.beginDecisionObservation();try owner.acknowledgeDecision(owner.observeDecision(l,data:raw(stages["5"]!["receipt"]!))){}
        }
        try acknowledgeFive(switching);let originalCareer=career;let a=try switching.decisionSource(careerID:career)!
        let originalFixture=fixture;fixture=try reboundCareer(career+1);let b=try seed(switchRoot);try acknowledgeFive(b);let otherCareer=career;fixture=originalFixture
        try check(try switching.decisionSnapshot()?.intent.careerID==otherCareer,"global decision journal reused by B only after A witness/index")
        try check(try switching.decisionSource(careerID:originalCareer)==a,"A exact outcome remains after B global reuse")

        let(before,_,beforeOwner,beforeAccess,beforeAdmission,_)=try await environment("before-forward");before.beforeForward=true
        _=try await beforeOwner.perform(request(.begin,epoch:beforeAccess.epoch),access:beforeAccess)
        try await rejects("not observed never releases original intent"){_=try await beforeOwner.perform(request(.check,epoch:beforeAccess.epoch),access:beforeAccess)}
        try check(before.posts==1 && (try beforeAdmission.decisionSource(careerID:career))==nil,"before-forward stays unresolved with no extra POST")
        let(error,errorBroker,errorOwner,errorAccess,_,_)=try await environment("500");error.post500=true
        let unknown500=try await errorOwner.perform(request(.begin,epoch:errorAccess.epoch),access:errorAccess);let auth=await errorBroker.status()
        try check(unknown500.object["phase"] as? String=="unknown" && error.posts==1 && !auth.uncertainAuthentication,"POST500 is domain unknown, never business rejection or auth uncertainty")
        let(cancel,_,cancelOwner,cancelAccess,cancelAdmission,_)=try await environment("cancel");let fence=NativeLoadFence()
        let cancelView=try NativeLoadAccess(accountID:account,epoch:cancelAccess.epoch,viewID:"cancel-view",fences:[fence]);cancel.onReceipt={fence.invalidate()}
        try await rejects("view revoked during lookup cannot ack"){_=try await cancelOwner.perform(request(.begin,epoch:cancelAccess.epoch),access:cancelView)}
        try check(cancel.posts==1 && (try cancelAdmission.decisionSource(careerID:career))==nil,"cancelled authority retains unresolved original")

        let narrow=try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session",maximumReplyBytes:1024)
        let client=SessionHTTPClient(configuration:narrow,protocolClasses:[TestProtocol.self]);defer{client.close()};let budgetRequest=URLRequest(url:URL(string:"https://fixture.invalid/budget")!)
        TestProtocol.handler={_ in(200,["Content-Type":"application/json"],Data(repeating:32,count:2048))}
        try await rejects("generic stream budget unchanged"){_=try await client.send(budgetRequest)}
        let accepted=try await client.send(budgetRequest,budget:.nativeClubDecision);try check(accepted.data.count==2048,"dedicated Decision reply budget")
        TestProtocol.handler={_ in(200,["Content-Type":"application/json","Content-Length":String(128*1024+1)],Data([32]))}
        try await rejects("Decision envelope cannot exceed128KiB"){_=try await client.send(budgetRequest,budget:.nativeClubDecision)}
        let payload=4*((65536+2)/3)+16384;try check(4*((payload+2)/3)+1024<256*1024,"per-operation256KiB file covers64KiB receipt through two unescaped base64 envelopes")
        try await rejects("larger HTTP envelope does not widen64KiB receipt codec"){
            _=try DecisionReceipt(data:Data(repeating:32,count:65537),matching:decisionIntent(5))
        }
        let corruptRoot=root.appendingPathComponent("corrupt-index");let corrupt=try seed(corruptRoot)
        _=try corrupt.beginDecision(decisionIntent(5));let corruptLookup=try corrupt.beginDecisionObservation()
        try corrupt.acknowledgeDecision(corrupt.observeDecision(corruptLookup,data:raw(stages["5"]!["receipt"]!))){}
        let index=corruptRoot.appendingPathComponent("decision-latest-v1-"+scope.storageKey+"-career-\(career).json")
        try Data("torn".utf8).write(to:index)
        try await rejects("corrupt latest pointer fails closed"){_=try corrupt.decisionSource(careerID:career)}
        try await rejects("corrupt predecessor pointer cannot be overwritten"){
            _=try corrupt.beginDecision(decisionIntent(6))
        }

        for boundary in ["stage","ack","witness","index"]{
            let directory=root.appendingPathComponent("crash-"+boundary);let p=Process();p.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);p.arguments=["--child",directory.path,boundary,fixtureURL.path];p.standardOutput=Pipe();p.standardError=Pipe();try p.run();p.waitUntilExit()
            try check(p.terminationReason == .uncaughtSignal && p.terminationStatus==SIGKILL,"actual process kill at decision \(boundary)")
            let recovered=try NativeCommandAdmission(directory:directory,scope:scope);let source=try recovered.decisionSource(careerID:career)
            if boundary=="stage"{try check(source==nil && (try recovered.decisionSnapshot()?.acknowledged)==false,"staged outcome is not latest acknowledged authority")}
            else{try check(source?.acknowledged==true && source?.intent.expectedVersion==4,"only durable actual ack repairs witness/index");try check(try recovered.decisionSource(careerID:career)==source,"repair idempotent")}
        }
        print("Native decision bridge: \(checks) checks PASS; actual FIX-J02 values via URLProtocol/private files/SIGKILL; no live HTTP/UI/Keychain claim")
    }
}
