import Foundation
import Darwin

private final class MemoryStore:SessionSecretStore {
    var saved:SavedSession?
    func load(scope:String)->SavedSession? { saved }
    func save(_ value:SavedSession) { saved=value }
    func clear(scope:String) { saved=nil }
}
private enum ProbeFailure:Error { case configuration, assertion, protocolFailure }
@MainActor private final class Authorizer:NativeAppleAuthorizing {
    let signer:NativeFixtureRSASigner
    init(_ signer:NativeFixtureRSASigner) { self.signer=signer }
    var isPresenting:Bool { false }
    func cancel() {}
    func authorize(challenge:AppleChallenge)async throws->NativeAppleAuthorization {
        try NativeAppleAuthorization(credential:signer.credential(challenge:challenge,now:Date()),userID:NativeSignedFixtureConfiguration.subject)
    }
}
private func emit(_ event:String,_ fields:[String:Any]=[:])throws {
    var object=fields;object["event"]=event
    let data=try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.withoutEscapingSlashes])
    guard data.count<=16384 else { throw ProbeFailure.protocolFailure }
    FileHandle.standardOutput.write(data);FileHandle.standardOutput.write(Data([10]))
}
private func pause(_ event:String,_ fields:[String:Any]=[:])throws {
    try emit(event,fields)
    guard let line=readLine(),line=="continue" else { throw ProbeFailure.protocolFailure }
}
private func raw(_ object:Any)throws->Data { try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.withoutEscapingSlashes]) }
private func data(_ reply:BrokerReply)throws->[String:Any] {
    guard reply.status==200,let value=try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw ProbeFailure.assertion };return value
}

@main private struct PendingMatchWireProbe {
    @MainActor static func main()async {
        var stage="configuration",checks=[String]()
        func check(_ value:Bool,_ name:String)throws { guard value else { throw ProbeFailure.assertion };checks.append(name) }
        func reject(_ name:String,_ action:()async throws->Void)async throws {
            do { try await action() } catch { checks.append(name);return };throw ProbeFailure.assertion
        }
        do {
            let env=ProcessInfo.processInfo.environment
            guard let base=env["GAFFER_NATIVE_BASE"].flatMap(URL.init(string:)),let cookie=env["GAFFER_NATIVE_COOKIE_NAME"],
                  let path=env["GAFFER_PENDING_JOURNAL"],let phase=env["GAFFER_PENDING_PHASE"],["start","negative","observe","recover"].contains(phase),
                  let selectionText=env["GAFFER_PENDING_SELECTION"],let selectionData=selectionText.data(using:.utf8),
                  let selected=try JSONSerialization.jsonObject(with:selectionData) as? [String:Any] else { throw ProbeFailure.configuration }
            let directory=URL(fileURLWithPath:path),configuration=try SessionConfiguration(applicationBase:base,sessionCookieName:cookie,allowDebugLoopbackHTTP:true,appleClientID:NativeSignedFixtureConfiguration.audience)
            guard let fixture=try NativeSignedFixtureConfiguration.parse(environment:env,configuration:configuration,bundleID:NativeSignedFixtureConfiguration.audience) else { throw ProbeFailure.configuration }
            let signer=try NativeFixtureRSASigner(der:fixture.privateDER),store=MemoryStore()
            let broker=NativeSessionBroker(configuration:configuration,http:SessionHTTPClient(configuration:configuration),store:store)
            func authenticate()async throws->(Int,Int) {
                let driver=try NativeAppleSessionDriver(broker:broker,authorizer:Authorizer(signer),status:await broker.status(),clientID:NativeSignedFixtureConfiguration.audience,scene:UUID(),presentationIsCurrent:{true})
                let coordinator=AppleAuthCoordinator(driver:driver);try await coordinator.signIn()
                guard case .ready(let account,let wallet)=await coordinator.state,JournalScope.validID(account.id),account.email==nil else { throw ProbeFailure.assertion }
                return (account.id,wallet.balance)
            }
            stage="signed-authentication"
            let (account,balance)=try await authenticate(),status=await broker.status()
            try check(balance==(phase=="start" ? 500:499),"fresh signed authentication verifies exact current wallet")
            let library=try data(await broker.perform(.read(path:"/careers",accountID:account,epoch:status.epoch)))
            guard let careers=library["careers"] as? [[String:Any]],careers.count==1 else { throw ProbeFailure.assertion }
            let career=try MatchJSON.integer(careers[0]["id"],min:1),version=try MatchJSON.integer(careers[0]["version"],min:1)
            let scope=try JournalScope(applicationBase:base,accountID:account,allowDebugLoopbackHTTP:true),admission=try NativeCommandAdmission(directory:directory,scope:scope)
            try pause("identity_ready",["account_id":account,"career_id":career,"version":version,"balance":balance])
            var epoch=status.epoch,fence=NativeLoadFence()
            var access=try NativeLoadAccess(accountID:account,epoch:epoch,viewID:"pending-wire-1",fences:[fence])
            var selection=selected;selection["expected_version"]=2
            func request(_ action:CareerMatchAction,_ token:String?=nil,accountID:Int?=nil,requestEpoch:Int?=nil)throws->CareerMatchBridgeRequest {
                var body:[String:Any]=["version":1,"binding":"pending-wire","action":action.rawValue,"accountID":accountID ?? account,"epoch":requestEpoch ?? epoch,"careerID":career]
                if action == .begin { body.merge(selection,uniquingKeysWith:{$1}) };if let token { body["confirmationID"]=token }
                return try CareerMatchBridgeRequest(body:body,binding:"pending-wire")
            }
            func snapshot()throws->MatchJournalSnapshot {
                guard let value=try admission.matchSnapshot(),value.intent.careerID==career,value.intent.scope==scope,value.intent.expectedVersion==2,value.intent.fixtureIndex == -4 else { throw ProbeFailure.assertion };return value
            }
            func journalHash()throws->String {
                var values:[String:String]=[:]
                for file in try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil) where file.pathExtension=="json" && file.lastPathComponent.contains(scope.storageKey) {
                    values[file.lastPathComponent]=journalSHA256(try Data(contentsOf:file))
                }
                return journalSHA256(try raw(values))
            }
            func pendingFields()throws->[String:Any] {
                let value=try snapshot()
                return ["operation_id":value.intent.operationID,"intent_sha256":value.intent.digest,"submission_sha256":journalSHA256(value.intent.submissionJSON),"expected_version":value.intent.expectedVersion,"revision":value.revision,"acknowledged":value.acknowledged,"journal_sha256":try journalHash()]
            }
            if phase=="start" {
                stage="single-owned-load"
                let load=NativeCareerLoadController(broker:broker,directory:directory)
                func loadRequest(_ action:CareerLoadAction)throws->CareerLoadBridgeRequest {
                    try CareerLoadBridgeRequest(body:["version":1,"binding":"pending-wire","action":action.rawValue,"accountID":account,"epoch":epoch,"careerID":career],binding:"pending-wire")
                }
                let loaded=try await load.perform(loadRequest(.begin),access:access)
                try check(loaded.phase=="confirmed","one original native load verifies its exact receipt")
                let resumed=try await load.perform(loadRequest(.resume),access:access)
                try check(resumed.career?.id==career && resumed.career?.version==2,"free load continuation returns actual owned version2")
                try check(try await broker.readNativeAppleWallet(accountID:account,expectedEpoch:epoch).balance==499,"one paid load leaves499")
                try pause("load_confirmed",["account_id":account,"career_id":career,"version":2,"balance":499])
                let squad=try data(await broker.perform(.read(path:"/careers/\(career)/football/squad",accountID:account,epoch:epoch)))
                let fixtures=try data(await broker.perform(.read(path:"/careers/\(career)/football/fixtures",accountID:account,epoch:epoch)))
                guard let players=squad["players"] as? [[String:Any]],let starting=selection["starting"] as? [Int],let bench=selection["bench"] as? [Int],
                      let rows=fixtures["fixtures"] as? [[String:Any]] else { throw ProbeFailure.assertion }
                try check(Set(starting+bench).isSubset(of:Set(try players.map { try MatchJSON.integer($0["selection_key"]) })),"explicit selected keys belong to real owned squad")
                try check(rows.contains { ($0["fixture_index"] as? Int) == -4 && ($0["playable"] as? Bool)==true },"actual first friendly is available")
                stage="original-match-dispatch"
                var mints=0
                let owner=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{
                    mints+=1;guard mints==1 else { throw ProbeFailure.assertion }
                    let value=try NativeSecureRandom.operationID()
                    try pause("operation_minted",["account_id":account,"career_id":career,"operation_id":value,"expected_version":2]);return value
                })
                let reply=try await owner.perform(request(.begin),access:access)
                try check(reply.object["phase"] as? String=="unknown" && mints==1,"lost reply stays unknown with one native UUID")
                try check(try !snapshot().acknowledged,"domain pending record is durable and unacknowledged")
                let current=await broker.status();try check(!current.uncertainAuthentication && current.account?.id==account,"domain loss does not invent authentication uncertainty")
                try pause("dispatch_unknown",pendingFields());throw ProbeFailure.protocolFailure // Parent must SIGKILL here.
            }
            stage="same-scope-startup"
            let before=try journalHash()
            var unexpectedMints=0
            let owner=NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{unexpectedMints+=1;throw ProbeFailure.assertion})
            let restored=try await owner.perform(request(.status),access:access)
            try check(restored.object["phase"] as? String=="unknown" && !snapshot().acknowledged,"fresh executable exposes unknown, never automatically acknowledges")
            try check(try before==journalHash(),"startup and signed reauthentication leave domain journal unchanged")
            try pause("startup_unknown",pendingFields())
            let port=NativeFirstFriendlyPort(broker:broker,admission:admission)
            func receipt()async throws->MatchReceipt {
                let context=try await port.context(access:access)
                return try await port.receipt(snapshot().intent,context:context,access:access)
            }
            if phase=="negative" {
                stage="public-not-observed"
                try check(!(try await receipt()).completed,"actual exact public receipt is valid not_observed")
                try await reject("not_observed Check cannot authorize acknowledgement") { _=try await owner.perform(request(.check),access:access) }
                try await reject("unknown command cannot free-resume") { _=try await owner.perform(request(.resume),access:access) }
                try await reject("unknown command cannot mint another match intent") { _=try await owner.perform(request(.begin),access:access) }
                try await reject("pending match excludes new load admission") { try admission.locked { try admission.validateNewLoad() } }
                try await reject("pending match excludes weekly admission") { try admission.requireWeeklyStageAvailable() }
                try await reject("pending match excludes Decision admission") { try admission.requireDecisionStageAvailable() }
                try check(unexpectedMints==0 && !snapshot().acknowledged,"negative receipt never resets or rekeys original pending operation")
                try emit("phase_complete",["result":"PASS","phase":phase,"checks":checks,"pending":try pendingFields(),"balance":try await broker.readNativeAppleWallet(accountID:account,expectedEpoch:epoch).balance]);return
            }
            if phase=="recover" {
                stage="restart-before-new-check"
                try await reject("positive server result cannot resume before new explicit Check") { _=try await owner.perform(request(.resume),access:access) }
                try await reject("restarted candidate cannot confirm before new explicit Check") { _=try await owner.perform(request(.confirm,String(repeating:"A",count:43)),access:access) }
                try check(try journalHash()==before && !snapshot().acknowledged && unexpectedMints==0,"restart negatives keep exact original journal unacknowledged without a new UUID")
            }
            stage="explicit-public-observation"
            let found=try await owner.perform(request(.check),access:access)
            guard let initialToken=found.object["confirmationID"] as? String else { throw ProbeFailure.assertion }
            let observed=try await receipt();guard let effect=observed.effect else { throw ProbeFailure.assertion }
            try check(observed.completed && !snapshot().acknowledged,"positive exact public receipt alone does not acknowledge")
            if phase=="observe" {
                var fields=try pendingFields();fields["report_identity_sha256"]=effect.reportIdentitySHA256
                try pause("receipt_observed",fields);throw ProbeFailure.protocolFailure // Parent kills before confirmation.
            }
            stage="latest-observation-faults"
            var token=initialToken
            for mode in ["503","malformed"] {
                try pause("arm_receipt_fault",["mode":mode])
                try await reject("failed latest receipt invalidates candidate "+mode) { _=try await owner.perform(request(.check),access:access) }
                try await reject("older candidate cannot acknowledge after "+mode) { _=try await owner.perform(request(.confirm,token),access:access) }
                try check(try !snapshot().acknowledged,"failed latest observation retains pending intent")
                let next=try await owner.perform(request(.check),access:access);guard let value=next.object["confirmationID"] as? String else { throw ProbeFailure.assertion };token=value
            }
            stage="view-and-account-isolation"
            fence.invalidate()
            try await reject("revoked view cannot confirm old receipt") { _=try await owner.perform(request(.confirm,token),access:access) }
            fence=NativeLoadFence();access=try NativeLoadAccess(accountID:account,epoch:epoch,viewID:"pending-wire-2",fences:[fence])
            let current=try await owner.perform(request(.check),access:access);guard let staleToken=current.object["confirmationID"] as? String,let password=env["GAFFER_PROBE_PASSWORD"],!password.isEmpty else { throw ProbeFailure.configuration }
            let oldAccess=access,oldEpoch=epoch,originalBytes=try journalHash()
            _=try await broker.perform(.logout)
            _=try await broker.perform(.bootstrap)
            _=try await broker.perform(.signIn(email:"alpha@session-probe.example.test",password:password))
            let outsider=await broker.status();guard let other=outsider.account,other.id != account else { throw ProbeFailure.assertion }
            let otherAccess=try NativeLoadAccess(accountID:other.id,epoch:outsider.epoch,viewID:"outsider-wire",fences:[NativeLoadFence()])
            let otherOwner=NativeFirstFriendlyController(broker:broker,directory:directory)
            let otherStatus=try await otherOwner.perform(request(.status,accountID:other.id,requestEpoch:outsider.epoch),access:otherAccess)
            try check(otherStatus.object["phase"] as? String=="empty","different verified account sees no original pending record")
            let denied=try await broker.perform(.read(path:"/careers/\(career)",accountID:other.id,epoch:outsider.epoch))
            let deniedReceipt=try await broker.readNativeFirstFriendly(NativeMatchTarget(careerID:career,operationID:snapshot().intent.operationID,accountID:other.id,epoch:outsider.epoch),kind:.receipt)
            try check(denied.status==404 && deniedReceipt.status==404,"actual other account career and exact receipt are opaque404")
            try await reject("old account context cannot consume its candidate") { _=try await owner.perform(request(.confirm,staleToken,requestEpoch:oldEpoch),access:oldAccess) }
            try check(try journalHash()==originalBytes,"account switch does not erase or alter original journal")
            try pause("outsider_verified",["account_id":other.id,"owner_account_id":account])
            _=try await broker.perform(.logout);let (returned,wallet)=try await authenticate()
            try check(returned==account && wallet==499,"same signed owner returns with no regrant")
            epoch=await broker.status().epoch;access=try NativeLoadAccess(accountID:account,epoch:epoch,viewID:"pending-wire-3",fences:[NativeLoadFence()])
            try await reject("old epoch token remains unusable after returning") { _=try await owner.perform(request(.confirm,staleToken,requestEpoch:oldEpoch),access:oldAccess) }
            try check(try journalHash()==originalBytes && !snapshot().acknowledged,"returning owner still has original unresolved operation")
            stage="explicit-latest-acknowledgement"
            let latest=try await owner.perform(request(.check),access:access)
            guard let latestToken=latest.object["confirmationID"] as? String else { throw ProbeFailure.assertion }
            try pause("before_explicit_ack",pendingFields())
            _=try await owner.perform(request(.confirm,latestToken),access:access)
            try check(try snapshot().acknowledged,"distinct explicit latest confirmation durably acknowledges")
            let free=try await owner.perform(request(.resume),access:access)
            guard let result=free.object["result"] as? [String:Any],let summary=result["summary"] as? [String:Any] else { throw ProbeFailure.assertion }
            try check(result["presentation"] as? String=="compact" && result["resultingVersion"] as? Int==3 && result["match"]==nil,"lost response recovers actual compact, never manufactured full frames")
            let fresh=NativeFirstFriendlyController(broker:broker,directory:directory),again=try await fresh.perform(request(.resume),access:access)
            try check(try raw(result)==raw(again.object["result"]!),"fresh owner free recovery returns same historical summary")
            let saved=try data(await broker.perform(.read(path:"/careers/\(career)",accountID:account,epoch:epoch)))
            try check(try MatchJSON.integer((saved["career"] as? [String:Any])?["version"],min:1)==3,"exactly one committed match leaves owned head3")
            try check(try await broker.readNativeAppleWallet(accountID:account,expectedEpoch:epoch).balance==499,"free recovery retains current wallet499")
            try check(try admission.cycleStage(careerID:career) == .match(3),"only witnessed match stage exists; no weekly submission")
            try emit("phase_complete",["result":"PASS","phase":phase,"checks":checks,"pending":try pendingFields(),"report_identity_sha256":effect.reportIdentitySHA256,"action_ids_sha256":effect.actionIDsSHA256,"summary_sha256":journalSHA256(try raw(summary)),"balance":499])
        } catch {
            try? emit("failed",["stage":stage,"code":"controlled_pending_probe_failed"])
            exit(1)
        }
    }
}
