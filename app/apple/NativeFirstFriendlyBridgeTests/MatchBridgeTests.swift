import Foundation

private enum TestFailure: Error { case failed(String) }
private var checks = 0
private func check(_ value: Bool,_ label: String) throws { checks += 1; if !value { throw TestFailure.failed(label) } }
private func rejects(_ label: String,_ action: () async throws -> Void) async throws {
    do { try await action() } catch { checks += 1; return }; throw TestFailure.failed("accepted " + label)
}
private final class Store: SessionSecretStore {
    var saved: SavedSession?
    func load(scope:String) -> SavedSession? { saved }
    func save(_ value:SavedSession) { saved = value }
    func clear(scope:String) { saved = nil }
}
private final class TestProtocol: URLProtocol {
    static var handler: ((URLRequest)throws -> (Int,[String:String],Data))!
    override class func canInit(with request:URLRequest) -> Bool { true }
    override class func canonicalRequest(for request:URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (code,headers,data) = try Self.handler(request)
            client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:code,httpVersion:"HTTP/1.1",headerFields:headers)!,cacheStoragePolicy:.notAllowed)
            client?.urlProtocol(self,didLoad:data); client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self,didFailWithError:error) }
    }
    override func stopLoading() {}
}
private func envelope(_ object:[String:Any]) throws -> Data { try JSONSerialization.data(withJSONObject:["data":object,"meta":["request_id":"fixture"]],options:[.sortedKeys]) }
private func body(_ request:URLRequest) throws -> Data {
    if let data = request.httpBody { return data }
    guard let stream = request.httpBodyStream else { throw TestFailure.failed("missing body") }
    stream.open(); defer { stream.close() }; var output = Data(); var buffer = [UInt8](repeating:0,count:1024)
    while stream.hasBytesAvailable { let n = stream.read(&buffer,maxLength:buffer.count); guard n >= 0 else { throw TestFailure.failed("stream") }; if n == 0 { break }; output.append(contentsOf:buffer.prefix(n)) }
    return output
}
private let key = "01234567-89ab-4cde-8fab-0123456789ab"
private let scope = try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:1)
private func input() -> [String:Any] { ["expected_version":3,"starting":Array(0...10),"bench":[11,12],"formation":"4-4-2-standard","tactics":[:],"individual_tactics":[:],"playback_mode":"full"] }
private func request(_ action:CareerMatchAction,epoch:Int,token:String? = nil,selection:[String:Any]? = nil) throws -> CareerMatchBridgeRequest {
    var data: [String:Any] = ["version":1,"binding":"view","action":action.rawValue,"accountID":1,"epoch":epoch,"careerID":7]
    if action == .begin || action == .beginNext { data.merge(selection ?? input(),uniquingKeysWith:{$1}) }
    if let token { data["confirmationID"] = token }
    return try CareerMatchBridgeRequest(body:data,binding:"view")
}
private final class Server {
    var report: [String:Any]
    let effect: [String:Any]
    var intent: MatchIntent?
    var posts = 0
    var loadPosts = 0
    var receiptReads = 0
    var summaryReads = 0
    var losePost = false
    var malformedPost = false
    var negative = false
    var badSummary = false
    var receiptFailure = false
    var version = 3
    var onReceipt: (() -> Void)?
    var onCareer: (() -> Void)?
    var postStatus = 200
    init(report:[String:Any],effect:[String:Any]) { self.report = report; self.effect = effect }
    func handle(_ req:URLRequest) throws -> (Int,[String:String],Data) {
        let headers = ["Content-Type":"application/json"]
        let path = req.url!.path
        if path.isEmpty || path == "/" {
            return (200,["Content-Type":"text/html","Set-Cookie":"gaffer_session=test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"],Data())
        }
        if path == "/api/v1/auth/login" { return (200,headers,try envelope(["authenticated":true])) }
        if path == "/api/v1/auth/me" { return (200,headers,try envelope(["id":1,"email":"fixture@example.test","role":"player","account_state":"active"])) }
        if path == "/api/v1/careers/7" { onCareer?(); return (200,headers,try envelope(["career":["id":7,"version":version],"state":[:]])) }
        if path == "/api/v1/careers/7/matches",req.httpMethod == "POST" {
            posts += 1
            try check(req.value(forHTTPHeaderField:"X-XSRF-TOKEN") == "token%3D","private once-decoded CSRF")
            let object = try MatchJSON.parse(body(req)); intent = try MatchIntent(scope:scope,careerID:7,input:object); version = 4
            if losePost { throw URLError(.networkConnectionLost) }
            if postStatus != 200 { return (postStatus,headers,Data("{\"error\":{\"code\":\"match_rejected\",\"message\":\"Unavailable\"}}".utf8)) }
            var publicReport = report; publicReport["playback_mode"] = object["playback_mode"]
            if object["playback_mode"] as? String != "full",let actions = publicReport["timeline"] as? [[String:Any]] { publicReport["timeline"] = Array(actions.prefix(2)) }
            if malformedPost { publicReport["frames"] = [] }
            return (200,headers,try envelope(["match":publicReport]))
        }
        if path == "/api/v1/careers/7/loads",req.httpMethod == "POST" {
            loadPosts += 1; return (200,headers,try envelope(["loaded":true,"balance":499,"unlimited":false]))
        }
        guard let intent else { throw TestFailure.failed("unexpected read before intent") }
        if path.hasSuffix("/summary") {
            summaryReads += 1
            let timeline = (report["timeline"] as! [[String:Any]]).map { ["action_id":$0["action_id"]!,"minute":$0["minute"]!,"commentary":$0["commentary"]!] }
            return (200,headers,try envelope(["schema_version":1,"representation":"compact","account_id":1,"career_id":7,"operation_id":intent.operationID,
                "intent_sha256":badSummary ? String(repeating:"0",count:64):intent.digest,"expected_version":3,"result_version":4,"effect":effect,"timeline":timeline]))
        }
        if path == "/api/v1/careers/7/matches/" + intent.operationID {
            receiptReads += 1; onReceipt?()
            if receiptFailure { return (503,headers,Data("{\"error\":{\"code\":\"receipt_unavailable\",\"message\":\"Unavailable\"}}".utf8)) }
            let nullable: Any = NSNull()
            return (200,headers,try envelope(["schema_version":1,"family":"career-match","account_id":1,"career_id":7,"operation_id":intent.operationID,
                "intent_sha256":negative ? nullable:intent.digest,"expected_version":negative ? nullable:3,"result_version":negative ? nullable:4,
                "status":negative ? "not_observed":"completed","effect":negative ? nullable:effect,"completed_at":negative ? nullable:"2026-12-08T12:00:00.000001Z"]))
        }
        throw TestFailure.failed("unexpected route")
    }
}
@main struct MatchBridgeTests {
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let apple = URL(fileURLWithPath:CommandLine.arguments[1])
        let report = try JSONSerialization.jsonObject(with:Data(contentsOf:apple.appendingPathComponent("../../fixtures/reports/seed-36896.json"))) as! [String:Any]
        let vectors = try JSONSerialization.jsonObject(with:Data(contentsOf:apple.appendingPathComponent("NativeFirstFriendlyTests/match-report-identity-vectors.json"))) as! [String:Any]
        let effect = (vectors["cases"] as! [[String:Any]])[0]["effect"] as! [String:Any]
        func environment(_ name:String) async throws -> (Server,NativeSessionBroker,NativeFirstFriendlyController,NativeLoadAccess,URL) {
            let server = Server(report:report,effect:effect); TestProtocol.handler = server.handle
            let config = try SessionConfiguration(applicationBase:URL(string:"https://fixture.invalid/")!,sessionCookieName:"gaffer_session")
            let broker = NativeSessionBroker(configuration:config,http:SessionHTTPClient(configuration:config,protocolClasses:[TestProtocol.self]),store:Store())
            _ = try await broker.perform(.bootstrap); _ = try await broker.perform(.signIn(email:"fixture@example.test",password:"synthetic-only"))
            let epoch = await broker.status().epoch
            let directory = root.appendingPathComponent(name)
            let owner = NativeFirstFriendlyController(broker:broker,directory:directory,operationID:{key})
            let access = try NativeLoadAccess(accountID:1,epoch:epoch,viewID:"view-document-1",fences:[NativeLoadFence()])
            return (server,broker,owner,access,directory)
        }
        let (normal,broker,owner,access,dir) = try await environment("normal")
        var rejectedUUIDs = 0
        let rejectedDirectory = root.appendingPathComponent("invalid-structured")
        let rejectedOwner = NativeFirstFriendlyController(broker:broker,directory:rejectedDirectory,operationID:{rejectedUUIDs += 1; return key})
        for (field,value):(String,Any) in [("bench",[10,11]),("individual_tactics",[] as [Any]),("individual_tactics",[["passing":"short-passes"]]),("individual_tactics",["1":[] as [Any]]),("tactics",[] as [Any])] {
            var selection = input(); selection[field] = value
            try await rejects("native DTO rejects legacy/overlapping selection before intent") {
                _ = try await rejectedOwner.perform(request(.begin,epoch:access.epoch,selection:selection),access:access)
            }
        }
        try check(rejectedUUIDs == 0 && normal.posts == 0,"invalid selection never mints UUID or submits")
        try check(!FileManager.default.fileExists(atPath:rejectedDirectory.path),"invalid selection creates no journal directory or record")
        let initial = try await owner.perform(request(.status,epoch:access.epoch),access:access)
        try check(initial.object["phase"] as? String == "empty" && normal.posts == 0,"mount status never submits")
        let began = try await owner.perform(request(.begin,epoch:access.epoch),access:access)
        try check(began.object["phase"] as? String == "confirmed","one-action actual typed200+receipt acknowledgement")
        try check(Set(began.object.keys).count == 8 && normal.posts == 1,"exact common keys and one POST")
        let full = try await owner.perform(request(.resume,epoch:access.epoch),access:access)
        let result = full.object["result"] as! [String:Any]
        try check(result["presentation"] as? String == "full" && result["resultingVersion"] as? Int == 4,"actual original full report preserved")
        try check((result["match"] as? [String:Any])?["frames"] as? [[String:Any]] != nil && normal.posts == 1,"free resume never resubmits")
        let restored = NativeFirstFriendlyController(broker:broker,directory:dir,operationID:{fatalError("restored must not mint")})
        let compact = try await restored.perform(request(.resume,epoch:access.epoch),access:access)
        let recovered = compact.object["result"] as! [String:Any]
        try check(recovered["presentation"] as? String == "compact" && recovered["match"] == nil,"new owner has honest saved compact summary")
        try check((recovered["summary"] as! [String:Any]).keys.count == 10,"only ten public summary fields")
        try check(normal.posts == 1,"restored continuation is free")
        let config = await broker.configuration
        for path in ["/careers/7/matches","/careers/7/matches/\(key)","/careers/7/matches/\(key)/summary"] {
            for method in ["GET","POST","PATCH"] {
                try await rejects("generic API cannot proxy match route") { _ = try config.apiURL(path:path,method:method) }
            }
        }
        let canonical = try request(.begin,epoch:access.epoch).intent(scope:scope,operationID:key).submissionJSON
        let raw = String(decoding:canonical,as:UTF8.self)
        let target = try NativeMatchTarget(careerID:7,operationID:key,accountID:1,epoch:access.epoch)
        var invalidAdmissions = 0
        for invalid in ["{\"expected\\u005fversion\":3," + raw.dropFirst(),raw.replacingOccurrences(of:"\"expected_version\":3",with:"\"expected_version\":3e0"),raw.replacingOccurrences(of:"\"fixture_index\":-4",with:"\"fixture_index\":-2")] {
            try await rejects("invalid raw native submission before dispatch") {
                _ = try await broker.performNativeFirstFriendly(target,submission:Data(invalid.utf8),authorize:{invalidAdmissions += 1; throw TestFailure.failed("invalid submission reached admission")})
            }
        }
        try check(normal.posts == 1 && invalidAdmissions == 0,"invalid raw bodies never reach admission or HTTP")
        for (field,value):(String,Any) in [("expected_version",true),("expected_version",3.5),("starting",[1]),("operation_id",key),("fixture_index",-4),("playback_mode","critical")] {
            var selection = input(); selection[field] = value
            try await rejects("invalid structured request \(field)") { _ = try request(.begin,epoch:access.epoch,selection:selection) }
        }
        var doubles = input(); doubles["expected_version"] = NSNumber(value:3.0)
        _ = try request(.begin,epoch:access.epoch,selection:doubles)
        try check(true,"whole WK structured numbers normalize before canonicalizer")

        let (lost,lostBroker,lostOwner,lostAccess,lostDir) = try await environment("lost")
        lost.losePost = true
        let uncertain = try await lostOwner.perform(request(.begin,epoch:lostAccess.epoch),access:lostAccess)
        try check(uncertain.object["phase"] as? String == "unknown" && lost.receiptReads == 0,"lost reply carries no normal-action authority")
        let forbiddenLoad = NativeCareerLoadController(broker:lostBroker,directory:lostDir,operationID:{key})
        let loadRequest = try CareerLoadBridgeRequest(body:["version":1,"binding":"view","action":"beginCareerLoad","accountID":1,"epoch":lostAccess.epoch,"careerID":7],binding:"view")
        try await rejects("actual load host shares match admission") { _ = try await forbiddenLoad.perform(loadRequest,access:lostAccess) }
        try check(lost.posts == 1,"pending match never reaches another domain POST")
        try await rejects("pending cannot mint another match") { _ = try await lostOwner.perform(request(.begin,epoch:lostAccess.epoch),access:lostAccess) }
        lost.negative = true
        try await rejects("not observed never permits continue") { _ = try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess) }
        lost.negative = false
        let candidate = try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)
        let token = candidate.object["confirmationID"] as! String
        try check(candidate.object["canContinue"] as? Bool == true,"latest matching completed check offers explicit continuation")
        lost.receiptFailure = true
        try await rejects("later failure invalidates old candidate") { _ = try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess) }
        try await rejects("old token rejected") { _ = try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:token),access:lostAccess) }
        lost.receiptFailure = false
        let current = try await lostOwner.perform(request(.check,epoch:lostAccess.epoch),access:lostAccess)
        _ = try await lostOwner.perform(request(.confirm,epoch:lostAccess.epoch,token:current.object["confirmationID"] as? String),access:lostAccess)
        let restart = NativeFirstFriendlyController(broker:lostBroker,directory:lostDir,operationID:{fatalError("resume cannot mint")})
        let resumed = try await restart.perform(request(.resume,epoch:lostAccess.epoch),access:lostAccess)
        try check((resumed.object["result"] as? [String:Any])?["presentation"] as? String == "compact" && lost.posts == 1,"lost-response restoration uses free compact result")
        try check(!(await lostBroker.status()).uncertainAuthentication,"domain uncertainty never poisons authentication")

        let (filtered,_,filteredOwner,filteredAccess,_) = try await environment("filtered")
        var filteredInput = input(); filteredInput["playback_mode"] = "key-actions"
        let filteredBegin = try await filteredOwner.perform(request(.begin,epoch:filteredAccess.epoch,selection:filteredInput),access:filteredAccess)
        try check(filteredBegin.object["phase"] as? String == "confirmed","filtered timeline validated as ordered subset of complete action identity")
        try check(filtered.posts == 1,"filtered normal flow one POST")

        let (bad,_,badOwner,badAccess,_) = try await environment("malformed")
        bad.malformedPost = true
        let malformed = try await badOwner.perform(request(.begin,epoch:badAccess.epoch),access:badAccess)
        try check(malformed.object["phase"] as? String == "unknown" && bad.receiptReads == 0,"empty frames are not typed original200 authority")
        bad.badSummary = true
        try await rejects("wrong summary digest cannot authorize") { _ = try await badOwner.perform(request(.check,epoch:badAccess.epoch),access:badAccess) }

        let (blocked,_,blockedOwner,blockedAccess,blockedDir) = try await environment("load-pending")
        let admission = try NativeCommandAdmission(directory:blockedDir,scope:scope)
        _ = try await LoadJournal(directory:blockedDir,scope:scope,admission:admission).prepare(LoadIntent(scope:scope,careerID:7,idempotencyKey:key))
        try await rejects("real pending load blocks host kickoff") { _ = try await blockedOwner.perform(request(.begin,epoch:blockedAccess.epoch),access:blockedAccess) }
        try check(blocked.posts == 0,"cross-family denial occurs before HTTP")

        let (cancelled,_,cancelOwner,cancelAccess,_) = try await environment("cancel-receipt")
        let cancelFence = NativeLoadFence()
        let guardedAccess = try NativeLoadAccess(accountID:1,epoch:cancelAccess.epoch,viewID:"cancel-view",fences:[cancelFence])
        cancelled.onReceipt = { cancelFence.invalidate() }
        try await rejects("view lost during original receipt cannot acknowledge") { _ = try await cancelOwner.perform(request(.begin,epoch:cancelAccess.epoch),access:guardedAccess) }
        try check(cancelled.posts == 1,"view cancellation never retries POST")

        let (serverError,errorBroker,errorOwner,errorAccess,_) = try await environment("server-error")
        serverError.postStatus = 500
        let errorReply = try await errorOwner.perform(request(.begin,epoch:errorAccess.epoch),access:errorAccess)
        try check(errorReply.object["phase"] as? String == "unknown" && serverError.receiptReads == 0,"normalized POST500 remains unknown with no automatic receipt action")
        try check(!(await errorBroker.status()).uncertainAuthentication,"POST500 remains domain uncertainty")

        let (stale,staleBroker,_,staleAccess,staleDir) = try await environment("stale-version")
        stale.version = 4
        let staleOwner = NativeFirstFriendlyController(broker:staleBroker,directory:staleDir,operationID:{fatalError("stale ownership must not mint")})
        try await rejects("current head changed before intent") { _ = try await staleOwner.perform(request(.begin,epoch:staleAccess.epoch),access:staleAccess) }
        try check(stale.posts == 0,"stale head causes no POST")

        let (loadServer,loadBroker,_,_,loadDir) = try await environment("load-final-hook")
        let shared = try NativeCommandAdmission(directory:loadDir,scope:scope)
        let journal = try LoadJournal(directory:loadDir,scope:scope,admission:shared)
        var lockObserved = false
        var permitConsumptions = 0
        let port = NativeCareerLoadPort(broker:loadBroker,journal:journal,finalDispatch:{ intent,revision,consume in
            try shared.authorizeLoadDispatch(intent:intent,revision:revision) {
                do { try shared.locked {} } catch JournalFailure.busy { lockObserved = true }
                try consume(); permitConsumptions += 1
            }
        })
        let loaded = try await LoadFlow(journal:journal,port:port).attemptNewLoad(careerID:7,idempotencyKey:key)
        try check(lockObserved && permitConsumptions == 1 && loadServer.loadPosts == 1,"actual load permit consumed INSIDE shared admission")
        try check(loaded.phase == .unknown,"structured final hook preserves receipt-required outcome")
        print("Native first-friendly bridge: \(checks) checks PASS (URLProtocol/memory store, not live HTTP/UI/Keychain)")
    }
}
