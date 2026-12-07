import Foundation

private enum TestFailure: Error { case assertion(String) }
private func check(_ value: Bool, _ label: String) throws { if !value { throw TestFailure.assertion(label) } }
private func failure(_ action: () async throws -> Void) async throws {
    do { try await action(); throw TestFailure.assertion("expected failure") }
    catch let error as TestFailure { throw error }
    catch { }
}
private func json(_ data: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: ["data": data]) }
private let key = "01234567-89AB-4CDE-8FAB-0123456789AB"
private let cookies = "gaffer_session=private-session; Path=/; Secure; HttpOnly, XSRF-TOKEN=token%253D; Path=/; Secure"
private let headers = ["Content-Type": "application/json"]
private let errorJSON = Data("{\"error\":{\"code\":\"controlled_rejection\",\"message\":\"Rejected\"}}".utf8)
private final class SecretStore: SessionSecretStore {
    var record: SavedSession?
    func load(scope: String) throws -> SavedSession? { record }
    func save(_ record: SavedSession) throws { self.record = record }
    func clear(scope: String) throws { record = nil }
}
private final class WireProtocol: URLProtocol {
    static var wire: Wire!
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let result = try Self.wire.respond(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: result.0, httpVersion: nil, headerFields: result.1)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: result.2); client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}
private final class Wire {
    enum Post { case good, lostBefore, lostAfter, html, server500, numericLoaded, invalidCookie, exhausted, unauthorized, malformed401empty, malformed401numeric, malformed401message, wrong401code, malformed402empty, malformed402numeric }
    enum Receipt { case good, negative, malformed, failed, wrongKey, wrongDigest }
    var post: Post = .good
    var receipt: Receipt = .good
    var posts = 0, lookups = 0, freeReads = 0
    var committed = false
    var assertion: String?
    let directory: URL
    let scope: JournalScope
    init(directory: URL, scope: JournalScope) { self.directory = directory; self.scope = scope }
    func demand(_ condition: Bool, _ label: String) throws {
        if !condition { assertion = label; throw TestFailure.assertion(label) }
    }
    func respond(_ request: URLRequest) throws -> (Int, [String: String], Data) {
        let path = request.url!.path
        try demand(request.value(forHTTPHeaderField: "Authorization") == nil, "no caller authorization header")
        if path == "/game" { return (200, ["Set-Cookie": cookies], Data("private-bootstrap-HTML".utf8)) }
        if path.hasSuffix("/auth/login") { return (200, headers, json(["authenticated": true])) }
        if path.hasSuffix("/auth/me") { return (200, headers, json(["id": 1, "email": "alpha@example.test", "role": "player", "account_state": "active"])) }
        if path == "/game/api/v1/careers/7/loads" {
            posts += 1
            try demand(request.httpMethod == "POST", "only exact typed POST")
            var rawBody = request.httpBody ?? Data()
            if rawBody.isEmpty, let stream = request.httpBodyStream {
                stream.open(); defer { stream.close() }
                var buffer = [UInt8](repeating: 0, count: 512)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    try demand(count >= 0 && rawBody.count + max(0, count) <= 16 * 1024, "bounded Foundation request body stream")
                    if count == 0 { break }; rawBody.append(contentsOf: buffer.prefix(count))
                }
            }
            let body = (try? JSONSerialization.jsonObject(with: rawBody)) as? [String: String]
            try demand(body == ["idempotency_key": key], "exact original UUID body only")
            try demand(request.value(forHTTPHeaderField: "X-XSRF-TOKEN") == "token%3D", "once-decoded native XSRF")
            try demand(request.value(forHTTPHeaderField: "Cookie")?.contains("private-session") == true, "private cookie ownership")
            let envelope = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent(scope.storageKey + ".json"))) as! [String: Any]
            let payload = try JSONSerialization.jsonObject(with: Data(base64Encoded: envelope["payload"] as! String)!) as! [String: Any]
            try demand(payload["phase"] as? String == "dispatched", "durable dispatched record precedes actual HTTP attempt")
            if post == .lostBefore { throw URLError(.networkConnectionLost) }
            if post == .exhausted { return (402, headers, Data("{\"error\":{\"code\":\"load_credits_exhausted\",\"message\":\"No load game credits remain.\"}}".utf8)) }
            if post == .unauthorized { return (401, headers, Data("{\"error\":{\"code\":\"unauthenticated\",\"message\":\"Authentication is required.\"}}".utf8)) }
            if post == .malformed401empty { return (401, headers, Data("{\"error\":{}}".utf8)) }
            if post == .malformed401numeric { return (401, headers, Data("{\"error\":{\"code\":1,\"message\":2}}".utf8)) }
            if post == .malformed401message { return (401, headers, Data("{\"error\":{\"code\":\"unauthenticated\",\"message\":\" \"}}".utf8)) }
            if post == .wrong401code { return (401, headers, errorJSON) }
            if post == .malformed402empty { return (402, headers, Data("{\"error\":{}}".utf8)) }
            if post == .malformed402numeric { return (402, headers, Data("{\"error\":{\"code\":1,\"message\":2}}".utf8)) }
            committed = true
            switch post {
            case .lostAfter: throw URLError(.networkConnectionLost)
            case .html: return (200, ["Content-Type": "text/html"], Data("unexpected".utf8))
            case .server500: return (500, headers, errorJSON)
            case .numericLoaded: return (200, headers, json(["loaded": 1, "balance": 4, "unlimited": false]))
            case .invalidCookie: return (200, ["Content-Type": "application/json", "Set-Cookie": "gaffer_session=invalid; Path=/; Secure"], json(["loaded": true, "balance": 4, "unlimited": false]))
            default: return (200, headers, json(["loaded": true, "balance": 4, "unlimited": false]))
            }
        }
        if path == "/game/api/v1/careers/7/loads/" + key {
            lookups += 1
            try demand(request.httpMethod == "GET" && request.value(forHTTPHeaderField: "X-XSRF-TOKEN") == nil, "receipt is free native GET")
            if receipt == .failed { return (500, headers, errorJSON) }
            if receipt == .malformed { return (200, headers, json([:])) }
            let intent = try LoadIntent(scope: scope, careerID: 7, idempotencyKey: key)
            let observed = committed && receipt != .negative
            var result: [String: Any] = ["schema_version": 1, "family": "career-load", "account_id": 1, "career_id": 7,
                "idempotency_key": receipt == .wrongKey ? key.lowercased() : key,
                "intent_sha256": receipt == .wrongDigest ? String(repeating: "0", count: 64) : intent.digest,
                "status": observed ? "completed" : "not_observed", "effect": NSNull(), "completed_at": NSNull()]
            if observed { result["effect"] = ["credits_consumed": 1, "balance_after_load": 4, "unlimited": false]; result["completed_at"] = "2026-12-07T12:00:00Z" }
            return (200, headers, json(result))
        }
        if path == "/game/api/v1/careers/7" {
            freeReads += 1
            try demand(request.httpMethod == "GET", "continuation cannot charge")
            return (200, headers, json(["career": ["id": 7, "version": 4], "state": ["week": 1]]))
        }
        throw TestFailure.assertion("unsupported controlled route")
    }
}
private struct Fixture {
    let broker: NativeSessionBroker
    let journal: LoadJournal
    let port: NativeCareerLoadPort
    let flow: LoadFlow
    let wire: Wire
    init(root: URL) throws {
        let directory = root.appendingPathComponent(UUID().uuidString)
        let scope = try JournalScope(applicationBase: URL(string: "https://example.test/game/")!, accountID: 1)
        journal = try LoadJournal(directory: directory, scope: scope)
        let config = try SessionConfiguration(applicationBase: URL(string: scope.applicationBase)!, sessionCookieName: "gaffer_session")
        broker = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config, protocolClasses: [WireProtocol.self]), store: SecretStore())
        port = NativeCareerLoadPort(broker: broker, journal: journal)
        flow = LoadFlow(journal: journal, port: port)
        wire = Wire(directory: directory, scope: scope)
    }
    func login() async throws {
        WireProtocol.wire = wire
        _ = try await broker.perform(.bootstrap)
        _ = try await broker.perform(.signIn(email: "alpha@example.test", password: "synthetic-transient"))
    }
}
private final class InterceptPort: LoadSessionPort {
    enum Mode { case staleRevision, staleEpoch, duplicate }
    let original: NativeCareerLoadPort; let journal: LoadJournal; let broker: NativeSessionBroker; let mode: Mode
    var duplicateDenied = false
    init(_ fixture: Fixture, _ mode: Mode) { original = fixture.port; journal = fixture.journal; broker = fixture.broker; self.mode = mode }
    func verifiedContext() async throws -> LoadSessionContext? { try await original.verifiedContext() }
    func dispatchLoad(_ intent: LoadIntent, permit: LoadDispatchPermit) async throws -> LoadDispatchOutcome {
        if mode == .staleRevision { _ = try await journal.markUnknown(revision: permit.journalRevision) }
        if mode == .staleEpoch { _ = try await broker.perform(.identity) }
        let result = try await original.dispatchLoad(intent, permit: permit)
        if mode == .duplicate {
            do { _ = try await original.dispatchLoad(intent, permit: permit) }
            catch { duplicateDenied = true }
        }
        return result
    }
    func lookupReceipt(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data? { try await original.lookupReceipt(intent, expected: expected) }
    func readSavedCareer(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data { try await original.readSavedCareer(intent, expected: expected) }
}
@main
private struct PortTests {
    static func main() async {
        do {
            var checks = 0
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-native-port-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: root) }
            let config = try SessionConfiguration(applicationBase: URL(string: "https://example.test/game/")!, sessionCookieName: "gaffer_session")
            let target = try NativeLoadTarget(careerID: 7, idempotencyKey: key, accountID: 1, epoch: 2)
            try check(try config.nativeLoadURL(target, receipt: true).absoluteString == "https://example.test/game/api/v1/careers/7/loads/" + key, "typed receipt retains prefix and UUID case"); checks += 1
            for method in ["POST", "post", "DELETE", "PATCH"] {
                try await failure { _ = try config.apiURL(path: "/careers/7/loads", method: method) }; checks += 1
            }
            try await failure { _ = try config.apiURL(path: "/careers/7/loads/" + key, method: "GET") }; checks += 1
            let good = try Fixture(root: root); try await good.login()
            let pending = try await good.flow.attemptNewLoad(careerID: 7, idempotencyKey: key)
            let status = await good.broker.status()
            try check(pending.phase == .unknown && status.account?.id == 1 && !status.uncertainAuthentication && !status.domainWritesEnabled, "domain receipt lock is separate from active auth and UI capabilities"); checks += 1
            let handle = try await good.flow.observeReceipt()
            try check(try await good.journal.snapshot()?.phase == .unknown, "native receipt GET does not implicitly acknowledge"); checks += 1
            _ = try await good.flow.acknowledge(handle)
            _ = try await good.flow.continueWithoutCharge()
            _ = try await good.flow.continueWithoutCharge()
            try check(good.wire.posts == 1 && good.wire.lookups == 1 && good.wire.freeReads == 2 && good.wire.assertion == nil, "native exact request and noncharging continuation counts"); checks += 1
            await good.broker.close()
            print("Native port positive flow passed.")
            for mode in [Wire.Post.lostBefore, .lostAfter, .html, .server500, .numericLoaded, .invalidCookie, .exhausted, .unauthorized, .malformed401empty, .malformed401numeric, .malformed401message, .wrong401code, .malformed402empty, .malformed402numeric] {
                let f = try Fixture(root: root); try await f.login(); f.wire.post = mode
                if mode == .exhausted {
                    let result = try await f.flow.attemptNewLoad(careerID: 7, idempotencyKey: key)
                    try check(result.rejection == .explicitServerRejection, "normalized402 retained distinctly"); checks += 1
                } else { try await failure { _ = try await f.flow.attemptNewLoad(careerID: 7, idempotencyKey: key) }; checks += 1 }
                let state = await f.broker.status()
                try check(!state.uncertainAuthentication && (mode == .unauthorized ? state.account == nil : state.account?.id == 1), "domain failure cannot become uncertain authentication; definitive401 clears identity"); checks += 1
                try check(f.wire.posts == 1 && f.wire.assertion == nil, "one domain HTTP attempt without resend"); checks += 1
                try check(try await f.journal.snapshot()?.blocksNewIntent == true, "fault preserves durable domain lock"); checks += 1
                if mode == .lostAfter {
                    _ = try await f.flow.acknowledge(f.flow.observeReceipt()); _ = try await f.flow.continueWithoutCharge()
                    try check(f.wire.posts == 1 && f.wire.freeReads == 1, "lost committed response resolves only through explicit receipt and free continuation"); checks += 1
                } else if mode == .lostBefore {
                    try await failure { _ = try await f.flow.observeReceipt() }; checks += 1
                    try check(f.wire.posts == 1, "not_observed does not retry"); checks += 1
                }
                await f.broker.close()
            }
            for mode in [Wire.Receipt.negative, .malformed, .failed, .wrongKey, .wrongDigest] {
                let f = try Fixture(root: root); try await f.login()
                _ = try await f.flow.attemptNewLoad(careerID: 7, idempotencyKey: key)
                let older = try await f.flow.observeReceipt(); f.wire.receipt = mode
                try await failure { _ = try await f.flow.observeReceipt() }; checks += 1
                try await failure { _ = try await f.flow.acknowledge(older) }; checks += 1
                try check(try await f.journal.snapshot()?.phase == .unknown, "failed native observation invalidates older positive candidate"); checks += 1
                await f.broker.close()
            }
            for mode in [InterceptPort.Mode.staleRevision, .staleEpoch, .duplicate] {
                let f = try Fixture(root: root); try await f.login()
                let port = InterceptPort(f, mode); let flow = LoadFlow(journal: f.journal, port: port)
                if mode == .duplicate { _ = try await flow.attemptNewLoad(careerID: 7, idempotencyKey: key) }
                else { try await failure { _ = try await flow.attemptNewLoad(careerID: 7, idempotencyKey: key) } }
                try check(f.wire.posts == (mode == .duplicate ? 1 : 0), "last-point actual journal/epoch and one-use permit gate network count"); checks += 1
                if mode == .duplicate { try check(port.duplicateDenied, "native duplicate permit consumption denied"); checks += 1 }
                try check(try await f.journal.snapshot()?.blocksNewIntent == true, "preflight races retain domain outcome"); checks += 1
                await f.broker.close()
            }
            print("PASS native load port: \(checks) Foundation URLProtocol/private-cookie/real-journal checks. No actual backend HTTP, Keychain, WebKit, UI or game-write enablement.")
        } catch {
            if let wire = WireProtocol.wire {
                if let label = wire.assertion { print("Controlled wire assertion: " + label) }
                print("Controlled wire counts: POST=\(wire.posts), receipt=\(wire.lookups), free=\(wire.freeReads)")
            }
            print("FAIL native load port: \(error)"); exit(1)
        }
    }
}
