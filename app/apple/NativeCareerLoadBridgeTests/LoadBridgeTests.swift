import Foundation
import CryptoKit

private enum Failure: Error { case check(String) }
private var checks = 0
private func check(_ value: Bool, _ name: String) throws { checks += 1; if !value { throw Failure.check(name) } }
private func fails(_ name: String, _ action: () async throws -> Void) async throws {
    do { try await action(); throw Failure.check(name) }
    catch is CareerLoadBridgeFailure { checks += 1 }
    catch is SessionFailure { checks += 1 }
    catch is JournalFailure { checks += 1 }
    catch is LoadPortFailure { checks += 1 }
}
private func signalReady(_ semaphore: DispatchSemaphore) -> Bool { semaphore.wait(timeout: .now() + 5) == .success }
private final class Store: SessionSecretStore {
    var saved: SavedSession?
    func load(scope: String) -> SavedSession? { saved }
    func save(_ value: SavedSession) { saved = value }
    func clear(scope: String) { saved = nil }
}
private final class TestProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, [String: String], Data))!
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, headers, body) = try Self.handler(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body); client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}
private let headers = ["Content-Type": "application/json"]
private let cookie = "gaffer_session=test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"
private let key = "01234567-89ab-4cde-8f01-23456789abcd"
private func data(_ object: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: ["data": object, "meta": ["request_id": "synthetic-test"]]) }
private func body(_ request: URLRequest) throws -> Data {
    if let value = request.httpBody { return value }
    guard let stream = request.httpBodyStream else { throw Failure.check("missing body") }
    stream.open(); defer { stream.close() }
    var bytes = [UInt8](repeating: 0, count: 1024); var result = Data()
    while stream.hasBytesAvailable {
        let count = stream.read(&bytes, maxLength: bytes.count)
        guard count >= 0 else { throw Failure.check("body read") }
        if count == 0 { break }
        result.append(contentsOf: bytes.prefix(count)); guard result.count <= 16_384 else { throw Failure.check("body limit") }
    }
    return result
}
private final class Server {
    var accountID = 1
    var posts = 0
    var reads = 0
    var receiptReads = 0
    var key: String?
    var receiptMode = "completed"
    var failNormalReceipt = true
    var losePOST = false
    var freeFailure = false
    var outsider = false
    var onCareer: (() -> Void)?
    var onReceipt: (() -> Void)?
    var email: String { accountID == 1 ? "alpha@example.test" : "beta@example.test" }
    func receipt(key: String, account: Int = 1) -> [String: Any] {
        let preimage = "career-load:v1\nuser=\(account)\ncareer=3\nidempotency_key=\(key)\n"
        let digest = SHA256.hash(data: Data(preimage.utf8)).map { String(format: "%02x", $0) }.joined()
        let observed = receiptMode != "not_observed"
        return ["schema_version": 1, "family": "career-load", "account_id": account, "career_id": 3, "idempotency_key": key,
                "intent_sha256": receiptMode == "malformed" ? String(repeating: "0", count: 64) : digest,
                "status": observed ? "completed" : "not_observed",
                "effect": observed ? ["credits_consumed": 1, "balance_after_load": 499, "unlimited": false] : NSNull(),
                "completed_at": observed ? "2026-12-07T10:00:00Z" : NSNull()]
    }
    func handle(_ request: URLRequest) throws -> (Int, [String: String], Data) {
        let path = request.url!.path
        if path.isEmpty || path == "/" { return (200, ["Content-Type": "text/html", "Set-Cookie": cookie], Data()) }
        if path == "/api/v1/auth/login" { return (200, headers, data(["authenticated": true])) }
        if path == "/api/v1/auth/me" { return (200, headers, data(["id": accountID, "email": email, "role": "player", "account_state": "active"])) }
        if path == "/api/v1/careers/3" {
            reads += 1; onCareer?()
            if freeFailure || outsider { return (outsider ? 404 : 500, headers, Data("{\"error\":{\"code\":\"unavailable\",\"message\":\"Safe\"}}".utf8)) }
            return (200, headers, data(["career": ["id": 3, "version": 17], "state": ["fixture": "actual shape"]]))
        }
        if path == "/api/v1/careers/3/loads", request.httpMethod == "POST" {
            posts += 1
            let object = try JSONSerialization.jsonObject(with: body(request)) as! [String: String]
            key = object["idempotency_key"]
            if losePOST { throw URLError(.networkConnectionLost) }
            return (200, headers, data(["loaded": true, "balance": 499, "unlimited": false]))
        }
        if path.hasPrefix("/api/v1/careers/3/loads/") {
            receiptReads += 1; onReceipt?()
            if failNormalReceipt && posts > 0 && !losePOST && receiptReads == 1 { return (503, headers, Data("{\"error\":{\"code\":\"unavailable\",\"message\":\"Safe\"}}".utf8)) }
            if receiptMode == "failed" { return (503, headers, Data("{\"error\":{\"code\":\"unavailable\",\"message\":\"Safe\"}}".utf8)) }
            return (200, headers, data(receipt(key: request.url!.lastPathComponent, account: accountID)))
        }
        throw Failure.check("unexpected native route")
    }
}
private func configuration() throws -> SessionConfiguration { try SessionConfiguration(applicationBase: URL(string: "https://fixture.invalid/")!, sessionCookieName: "gaffer_session") }
private func makeBroker(_ server: Server) async throws -> NativeSessionBroker {
    let config = try configuration(); let broker = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config, protocolClasses: [TestProtocol.self]), store: Store())
    TestProtocol.handler = server.handle
    _ = try await broker.perform(.bootstrap); _ = try await broker.perform(.signIn(email: server.email, password: "synthetic-only"))
    return broker
}
private func request(_ action: CareerLoadAction, epoch: Int, account: Int = 1, career: Int = 3, token: String? = nil) throws -> CareerLoadBridgeRequest {
    var object: [String: Any] = ["version": 1, "binding": "view", "action": action.rawValue, "accountID": account, "epoch": epoch]
    if action != .status { object["careerID"] = career }
    if let token { object["confirmationID"] = token }
    return try CareerLoadBridgeRequest(body: object, binding: "view")
}
private func access(epoch: Int, account: Int = 1, view: String = "view-document-1", fence: NativeLoadFence = NativeLoadFence()) throws -> NativeLoadAccess {
    try NativeLoadAccess(accountID: account, epoch: epoch, viewID: view, fences: [fence])
}
private func directory() throws -> URL { let url = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-load-bridge-" + UUID().uuidString); try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]); return url }
private func json(_ value: CareerLoadBridgeReply) throws -> [String: Any] { try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as! [String: Any] }
private actor Gate {
    var entered = false
    var continuation: CheckedContinuation<Void, Never>?
    func wait() async { entered = true; await withCheckedContinuation { continuation = $0 } }
    func enteredGate() async { while !entered { await Task.yield() } }
    func release() { continuation?.resume(); continuation = nil }
}
@main private struct Tests {
    static func main() async throws {
        let common: [String: Any] = ["version": 1, "binding": "view", "action": CareerLoadAction.begin.rawValue, "accountID": 1, "epoch": 2, "careerID": 3]
        for (field, value): (String, Any) in [("accountID", true), ("accountID", 0), ("accountID", 1.5), ("epoch", -1), ("careerID", "3"), ("careerID", 9_007_199_254_740_992), ("version", true), ("binding", "wrong"), ("url", "/careers/3/loads"), ("idempotency_key", key)] {
            var object = common; object[field] = value
            do { _ = try CareerLoadBridgeRequest(body: object, binding: "view"); throw Failure.check("parser " + field) }
            catch is CareerLoadBridgeFailure { checks += 1 }
        }
        for action in CareerLoadAction.allCasesForTests {
            let parsed = try request(action, epoch: 2, token: action == .confirm ? String(repeating: "A", count: 43) : nil)
            try check(parsed.action == action, "five exact typed actions")
        }
        for token in [String(repeating: "A", count: 43) + "\n", String(repeating: "A", count: 42) + "B", String(repeating: "A", count: 44), "bad"] {
            do { _ = try request(.confirm, epoch: 2, token: token); throw Failure.check("noncanonical confirmation") }
            catch is CareerLoadBridgeFailure { checks += 1 }
        }
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        let server = Server(); let subject = try await makeBroker(server); let epoch = await subject.status().epoch
        var minted = 0
        let owner = NativeCareerLoadController(broker: subject, directory: root, operationID: { minted += 1; return key })
        let visible = try access(epoch: epoch)
        let empty = try await owner.perform(request(.status, epoch: epoch), access: visible)
        try check(empty.phase == "empty" && empty.careerID == nil && server.posts == 0 && minted == 0, "status/mount do not charge or mint")
        let emptyJSON = try json(empty)
        try check(Set(emptyJSON.keys) == ["accountID", "epoch", "careerID", "phase", "reason", "canCheckReceipt", "canContinue", "canResume"] && emptyJSON["reason"] is NSNull, "exact eight fields explicit null")
        try await fails("cross account request") { _ = try await owner.perform(request(.begin, epoch: epoch, account: 2), access: access(epoch: epoch, account: 2)) }
        try await fails("stale epoch request") { _ = try await owner.perform(request(.begin, epoch: epoch + 1), access: access(epoch: epoch + 1)) }
        try check(server.posts == 0 && minted == 0, "crossaccount/staleepoch reject before UUID or command")
        let begun = try await owner.perform(request(.begin, epoch: epoch), access: visible)
        try check(begun.phase == "unknown" && !begun.canContinue && server.posts == 1 && minted == 1, "received200 still unknown one minted UUID/POST")
        try await fails("double begin") { _ = try await owner.perform(request(.begin, epoch: epoch), access: visible) }
        try check(server.posts == 1 && minted == 1, "pending prevents replacement key/resend")
        let receipt = try await owner.perform(request(.check, epoch: epoch), access: visible)
        guard let confirmation = receipt.confirmationID else { throw Failure.check("confirmation") }
        try check(receipt.canContinue && !receipt.canResume && CareerLoadBridgeRequest.validConfirmation(confirmation), "latest completed receipt offers opaque explicit confirmation")
        let receiptJSON = try json(receipt)
        try check(receiptJSON.count == 9 && receiptJSON["confirmationID"] as? String == confirmation && receiptJSON["effect"] == nil && receiptJSON["balance"] == nil && receiptJSON["idempotency_key"] == nil, "no raw receipt/historicalbalance/key")
        let status = try await owner.perform(request(.status, epoch: epoch), access: visible)
        try check(!status.canContinue && !status.canResume && status.confirmationID == nil, "status never acknowledges/reissues confirmation")
        let confirmed = try await owner.perform(request(.confirm, epoch: epoch, token: confirmation), access: visible)
        try check(confirmed.phase == "confirmed" && confirmed.canResume && server.posts == 1, "explicit confirmation durable only")
        server.freeFailure = true
        try await fails("failed free continuation") { _ = try await owner.perform(request(.resume, epoch: epoch), access: visible) }
        server.freeFailure = false
        let resumed = try await owner.perform(request(.resume, epoch: epoch), access: visible)
        try check(resumed.phase == "consumed" && resumed.career?.id == 3 && resumed.career?.version == 17 && server.posts == 1, "free continuation after failedGET no extra debit")
        let resumedJSON = try json(resumed)
        try check(resumedJSON.count == 9 && Set((resumedJSON["career"] as! [String: Any]).keys) == ["id", "version"], "resume exact identity/version only")
        let restart = NativeCareerLoadController(broker: subject, directory: root)
        let restored = try await restart.perform(request(.status, epoch: epoch), access: visible)
        _ = try await restart.perform(request(.resume, epoch: epoch), access: visible)
        try check(restored.phase == "consumed" && restored.canResume && server.posts == 1, "new owner/realfile restored free resume only")
        try await fails("confirmation replay") { _ = try await owner.perform(request(.confirm, epoch: epoch, token: confirmation), access: visible) }

        // Direct core hooks: actual file bytes stay unchanged when the final atomic ack fence is invalid.
        let hookRoot = try directory(); defer { try? FileManager.default.removeItem(at: hookRoot) }
        let scope = try JournalScope(applicationBase: configuration().applicationBase, accountID: 1)
        let journal = try LoadJournal(directory: hookRoot, scope: scope)
        let intent = try LoadIntent(scope: scope, careerID: 3, idempotencyKey: key)
        let prepared = try await journal.prepare(intent); let dispatched = try await journal.markDispatched(revision: prepared.revision); let unknown = try await journal.markUnknown(revision: dispatched.revision)
        let observation = try await journal.beginObservation(revision: unknown.revision)
        let rawReceipt = try JSONSerialization.data(withJSONObject: server.receipt(key: key))
        try await journal.observe(observation, sourceScope: scope, receiptData: rawReceipt)
        let file = hookRoot.appendingPathComponent(scope.storageKey + ".json"); let before = try Data(contentsOf: file)
        let invalid = NativeLoadFence(valid: false)
        try await fails("atomic ack invalid fence") { _ = try await journal.acknowledge(observation, currentScope: scope) { try invalid.requireValid() } }
        let unchanged = try await journal.snapshot()
        try check(try Data(contentsOf: file) == before && unchanged?.phase == .unknown, "invalid fence exact no-write realfile")
        let latest = try await journal.beginObservation(revision: unknown.revision)
        try await journal.observe(latest, sourceScope: scope, receiptData: rawReceipt)
        _ = try await journal.acknowledge(latest, currentScope: scope) { try NativeLoadFence().requireValid() }
        try check((try await journal.snapshot())?.phase == .confirmed, "latest valid atomic ack succeeds")

        let gate = Gate()
        let holding = Task { try await subject.acknowledgeNativeLoad(accountID: 1, expectedEpoch: epoch) { await gate.wait() } }
        await gate.enteredGate()
        do { _ = try await subject.perform(.clearLocal); throw Failure.check("admission clear") } catch let error as SessionFailure { try check(error == .busy, "broker admission fences auth epoch through ack") }
        do { _ = try await subject.perform(.identity); throw Failure.check("admission identity") } catch let error as SessionFailure { try check(error == .busy, "identity cannot advance during durable ack") }
        await gate.release(); try await holding.value
        try check((await subject.status()).epoch == epoch, "broker actual epoch stable across ack")
        await subject.close()

        for scenario in ["not_observed", "malformed", "failed", "view", "newObservation", "lostPOST"] {
            let dir = try directory(); defer { try? FileManager.default.removeItem(at: dir) }
            let api = Server(); api.losePOST = scenario == "lostPOST"; let broker = try await makeBroker(api); let captured = await broker.status().epoch
            let service = NativeCareerLoadController(broker: broker, directory: dir, operationID: { key })
            let fence = NativeLoadFence(); let access = try access(epoch: captured, fence: fence)
            _ = try await service.perform(request(.begin, epoch: captured), access: access)
            let positive = try await service.perform(request(.check, epoch: captured), access: access)
            guard let oldToken = positive.confirmationID else { throw Failure.check("positive candidate") }
            if ["not_observed", "malformed", "failed"].contains(scenario) {
                api.receiptMode = scenario
                let negative = try await service.perform(request(.check, epoch: captured), access: access)
                try check(!negative.canContinue && negative.confirmationID == nil, "failed/negative newer observation no token")
            }
            if scenario == "view" { fence.invalidate() }
            if scenario == "newObservation" {
                let second = NativeCareerLoadController(broker: broker, directory: dir)
                let newer = try await second.perform(request(.check, epoch: captured), access: access)
                try await fails("older cannot confirm after other instance lookup") { _ = try await service.perform(request(.confirm, epoch: captured, token: oldToken), access: access) }
                let accepted = try await second.perform(request(.confirm, epoch: captured, token: newer.confirmationID), access: access)
                try check(accepted.phase == "confirmed", "older rejection cannot invalidate newer external observation")
            }
            if scenario == "lostPOST" {
                try check(api.posts == 1 && positive.canContinue, "lost committed response resolves by receipt no resend")
            } else {
                try await fails("stale observation/view token") { _ = try await service.perform(request(.confirm, epoch: captured, token: oldToken), access: access) }
                try check(api.posts == 1, "no extra POST on recovery failure")
            }
            await broker.close()
        }
        for ownership in [true, false] {
            let dir = try directory(); defer { try? FileManager.default.removeItem(at: dir) }
            let api = Server(); api.outsider = ownership; let broker = try await makeBroker(api); let captured = await broker.status().epoch
            let fence = NativeLoadFence(); var mints = 0
            if !ownership { api.onCareer = { fence.invalidate() } }
            let service = NativeCareerLoadController(broker: broker, directory: dir, operationID: { mints += 1; return key })
            try await fails("ownership/context before new intent") { _ = try await service.perform(request(.begin, epoch: captured), access: access(epoch: captured, fence: fence)) }
            try check(mints == 0 && api.posts == 0, "failed ownership/view check before mint/persist/dispatch")
            await broker.close()
        }
        for phase in [LoadPhase.prepared, .rejected] {
            let dir = try directory(); defer { try? FileManager.default.removeItem(at: dir) }
            let api = Server(); let blockedBroker = try await makeBroker(api); let captured = await blockedBroker.status().epoch
            let journal = try LoadJournal(directory: dir, scope: scope)
            let record = try await journal.prepare(intent)
            if phase == .rejected { _ = try await journal.recordRejection(revision: record.revision, reason: .preDispatchValidation) }
            let service = NativeCareerLoadController(broker: blockedBroker, directory: dir)
            let blocked = try await service.perform(request(.check, epoch: captured), access: access(epoch: captured))
            try check(blocked.phase == phase.rawValue && !blocked.canContinue && !blocked.canResume && blocked.confirmationID == nil, "prepared/rejected stay blocked despite completed lookup")
            try check(api.posts == 0, "never dispatch restored prepared or rejected")
            await blockedBroker.close()
        }
        let overlapRoot = try directory(); defer { try? FileManager.default.removeItem(at: overlapRoot) }
        let overlapAPI = Server(); let overlapBroker = try await makeBroker(overlapAPI); let overlapEpoch = await overlapBroker.status().epoch
        let overlap = NativeCareerLoadController(broker: overlapBroker, directory: overlapRoot, operationID: { key })
        let overlapAccess = try access(epoch: overlapEpoch)
        _ = try await overlap.perform(request(.begin, epoch: overlapEpoch), access: overlapAccess)
        let entered = DispatchSemaphore(value: 0); let release = DispatchSemaphore(value: 0)
        overlapAPI.onReceipt = { entered.signal(); _ = release.wait(timeout: .now() + 5) }
        let firstLookup = Task { try await overlap.perform(request(.check, epoch: overlapEpoch), access: overlapAccess) }
        let lookupStarted = await Task.detached { signalReady(entered) }.value
        try check(lookupStarted, "first receipt lookup dispatched")
        try await fails("new overlapping lookup refused") { _ = try await overlap.perform(request(.check, epoch: overlapEpoch), access: overlapAccess) }
        release.signal(); let late = try await firstLookup.value
        try check(!late.canContinue && late.confirmationID == nil && overlapAPI.posts == 1, "new failed overlapping check fences older positive")
        overlapAPI.onReceipt = nil
        let checkedAgain = try await overlap.perform(request(.check, epoch: overlapEpoch), access: overlapAccess)
        try check(checkedAgain.canContinue, "explicit latest check can recover after overlap")
        await overlapBroker.close()
        let corruptRoot = try directory(); defer { try? FileManager.default.removeItem(at: corruptRoot) }
        let corruptAPI = Server(); let corruptBroker = try await makeBroker(corruptAPI); let corruptEpoch = await corruptBroker.status().epoch
        let corruptFile = corruptRoot.appendingPathComponent(scope.storageKey + ".json")
        try Data("torn".utf8).write(to: corruptFile)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: corruptFile.path)
        let corrupt = NativeCareerLoadController(broker: corruptBroker, directory: corruptRoot)
        let unavailable = try await corrupt.perform(request(.status, epoch: corruptEpoch), access: access(epoch: corruptEpoch))
        try check(unavailable.phase == "unavailable" && !unavailable.canCheckReceipt && !unavailable.canContinue && !unavailable.canResume && corruptAPI.posts == 0, "corrupt journal never becomes empty/unlocked")
        await corruptBroker.close()
        let dispatchDir = try directory(); defer { try? FileManager.default.removeItem(at: dispatchDir) }
        let api = Server(); let portBroker = try await makeBroker(api)
        let dispatchJournal = try LoadJournal(directory: dispatchDir, scope: scope)
        let fence = NativeLoadFence()
        let port = NativeCareerLoadPort(broker: portBroker, journal: dispatchJournal, authorizeDispatch: { fence.invalidate(); try fence.requireValid() })
        let dispatchFlow = LoadFlow(journal: dispatchJournal, port: port)
        try await fails("last predispatch view fence") { _ = try await dispatchFlow.attemptNewLoad(careerID: 3, idempotencyKey: key) }
        let blocked = try await dispatchJournal.snapshot()
        try check(api.posts == 0 && blocked?.phase == .rejected && blocked?.rejection == .preDispatchValidation, "invalid final fence no request and retained rejected intent")
        await portBroker.close()
        // UX017 authority exists only on the direct positively returned dispatch, not recovered phase.
        for mode in ["normal", "not_observed", "malformed", "failed", "lostPOST", "freeFailure", "view"] {
            let dir = try directory(); defer { try? FileManager.default.removeItem(at: dir) }
            let api = Server(); api.failNormalReceipt = false
            if ["not_observed", "malformed", "failed"].contains(mode) { api.receiptMode = mode }
            api.losePOST = mode == "lostPOST"
            let broker = try await makeBroker(api); let captured = await broker.status().epoch
            let fence = NativeLoadFence(); let current = try access(epoch: captured, fence: fence)
            if mode == "view" { api.onReceipt = { fence.invalidate() } }
            var mints = 0
            let service = NativeCareerLoadController(broker: broker, directory: dir, operationID: { mints += 1; return key })
            if mode == "view" {
                try await fails("original view revoked during positive receipt") { _ = try await service.perform(request(.begin, epoch: captured), access: current) }
                let next = try await service.perform(request(.status, epoch: captured), access: access(epoch: captured, view: "new-document"))
                try check(next.phase == "unknown" && !next.canResume && api.posts == 1, "view revocation preserves unknown not ack")
            } else {
                let direct = try await service.perform(request(.begin, epoch: captured), access: current)
                try check(api.posts == 1 && mints == 1, "normal/recovery begins exactly one POST/UUID")
                if ["normal", "freeFailure"].contains(mode) {
                    try check(direct.phase == "confirmed" && direct.canResume && !direct.canContinue && direct.confirmationID == nil && api.receiptReads == 1, "one live positive action explicitly receipt-checks and atomically acknowledges")
                    try check(try json(direct).count == 8, "normal begin no new public fields")
                    if mode == "freeFailure" {
                        api.freeFailure = true
                        try await fails("normal ack followed by free read failure") { _ = try await service.perform(request(.resume, epoch: captured), access: current) }
                        let saved = try await service.perform(request(.status, epoch: captured), access: current)
                        try check(saved.phase == "confirmed" && saved.canResume && api.posts == 1, "free failure retains confirmed authority without debit")
                        api.freeFailure = false
                    }
                    let opened = try await service.perform(request(.resume, epoch: captured), access: current)
                    try check(opened.phase == "consumed" && opened.career?.version == 17 && api.posts == 1 && api.receiptReads == 1, "existing free continuation follows original click")
                } else {
                    try check(direct.phase == "unknown" && !direct.canResume, "failed original proof falls back to manual recovery")
                    if mode == "lostPOST" { try check(api.receiptReads == 0, "lost POST cannot borrow later completed receipt automatically") }
                    let lookups = api.receiptReads
                    api.receiptMode = "completed"
                    _ = try await service.perform(request(.status, epoch: captured), access: current)
                    try check(api.receiptReads == lookups, "status cannot revive discarded normal action")
                    let recovery = try await service.perform(request(.check, epoch: captured), access: current)
                    try check(recovery.phase == "unknown" && recovery.canContinue && !recovery.canResume, "standalone check only offers separate explicit confirm")
                }
            }
            await broker.close()
        }
        let supersededRoot = try directory(); defer { try? FileManager.default.removeItem(at: supersededRoot) }
        let supersededAPI = Server(); supersededAPI.failNormalReceipt = false
        let supersededBroker = try await makeBroker(supersededAPI); let supersededEpoch = await supersededBroker.status().epoch
        let superseded = NativeCareerLoadController(broker: supersededBroker, directory: supersededRoot, operationID: { key })
        let originalAccess = try access(epoch: supersededEpoch)
        let started = DispatchSemaphore(value: 0); let finish = DispatchSemaphore(value: 0)
        supersededAPI.onReceipt = { started.signal(); _ = finish.wait(timeout: .now() + 5) }
        let original = Task { try await superseded.perform(request(.begin, epoch: supersededEpoch), access: originalAccess) }
        let receiptStarted = await Task.detached { signalReady(started) }.value
        try check(receiptStarted, "normal action receipt awaits")
        try await fails("later failed check supersedes normal action") { _ = try await superseded.perform(request(.check, epoch: supersededEpoch), access: originalAccess) }
        finish.signal(); let supersededResult = try await original.value
        try check(supersededResult.phase == "unknown" && !supersededResult.canResume && supersededAPI.posts == 1, "newer observation cannot lend authority back to original action")
        await supersededBroker.close()
        print("Native load bridge: \(checks) checks passed")
    }
}
private extension CareerLoadAction { static var allCasesForTests: [Self] { [.status, .begin, .check, .confirm, .resume] } }
