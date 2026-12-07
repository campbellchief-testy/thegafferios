import Foundation

private enum TestFailure: Error { case failed(String) }
private func require(_ condition: Bool, _ name: String) throws {
    if !condition { throw TestFailure.failed(name) }
}
private func fails(_ name: String, _ action: () throws -> Void) throws {
    do { try action(); throw TestFailure.failed(name) }
    catch is SessionFailure { }
}
private func asyncFails(_ expected: SessionFailure, _ action: () async throws -> Void) async throws {
    do { try await action(); throw TestFailure.failed("expected " + expected.rawValue) }
    catch let error as SessionFailure { try require(error == expected, "failure expected " + expected.rawValue + " received " + error.rawValue) }
}
private func waitForSignal(_ semaphore: DispatchSemaphore) -> Bool { semaphore.wait(timeout: .now() + 5) == .success }
private final class MemoryStore: SessionSecretStore {
    var failSave = false
    var failClear = false
    var record: SavedSession?
    var savedData: Data?
    func load(scope: String) throws -> SavedSession? { record }
    func save(_ record: SavedSession) throws { if failSave { throw SessionFailure.secureStorageUnavailable }; self.record = record; savedData = try JSONEncoder().encode(record) }
    func clear(scope: String) throws { if failClear { throw SessionFailure.secureStorageUnavailable }; record = nil; savedData = nil }
}
private final class TestProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, [String: String], Data))!
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, headers, body) = try Self.handler(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            if case TestFailure.failed(let label) = error { print("URLProtocol test assertion: \(label)") }
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}
private let cookieHeader = "gaffer_session=session-a; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"
private func json(_ data: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: ["data": data], options: [.sortedKeys]) }
private let identity = ["id": 1, "email": "alpha@example.test", "role": "player", "account_state": "active"] as [String: Any]

@main
private struct CoreTests {
    static func main() async {
        do {
            var checks = 0
            let config = try SessionConfiguration(applicationBase: URL(string: "https://example.test/game/")!, sessionCookieName: "gaffer_session")
            for bad in ["http://example.test/", "https://user:secret@example.test/", "https://example.test/?token=secret", "https://example.test/game/../", "https://example.test/%67ame/"] {
                try fails("configuration denies unsafe origin/prefix") { _ = try SessionConfiguration(applicationBase: URL(string: bad)!, sessionCookieName: "gaffer_session") }; checks += 1
            }
            #if DEBUG
            _ = try SessionConfiguration(applicationBase: URL(string: "http://127.0.0.1:18765/")!, sessionCookieName: "gaffer_probe_session", allowDebugLoopbackHTTP: true)
            checks += 1
            #endif
            for method in ["POST", "DELETE", "PATCH", "PUT", "HEAD", "get"] {
                try fails("policy denies career commands and unsupported method") { _ = try config.apiURL(path: "/careers/1/matches", method: method) }; checks += 1
            }
            for path in ["/commerce/orders", "/commerce/orders/1", "/careers/1/loads", "//attacker.test/", "/careers/../auth/me", "/careers/%31", "/careers/1?x=y"] {
                try fails("policy denies unsupported read") { _ = try config.apiURL(path: path, method: "GET") }; checks += 1
            }
            try require(try config.apiURL(path: "/careers/1", method: "GET").absoluteString == "https://example.test/game/api/v1/careers/1", "API base retains deployment prefix"); checks += 1
            let trusted = TrustedGameFrame(mainFrame: true, matchesView: true, requestURL: URL(string: "gaffer://app/index.html#/store"), originProtocol: "gaffer", originHost: "app", originPort: 0, suppliedBinding: "view-binding")
            try trusted.validate(expectedBinding: "view-binding"); checks += 1
            for invalid in [
                TrustedGameFrame(mainFrame: false, matchesView: true, requestURL: URL(string: "gaffer://app/index.html"), originProtocol: "gaffer", originHost: "app", originPort: 0, suppliedBinding: "view-binding"),
                TrustedGameFrame(mainFrame: true, matchesView: false, requestURL: URL(string: "gaffer://app/index.html"), originProtocol: "gaffer", originHost: "app", originPort: 0, suppliedBinding: "view-binding"),
                TrustedGameFrame(mainFrame: true, matchesView: true, requestURL: URL(string: "https://example.test/"), originProtocol: "https", originHost: "example.test", originPort: 443, suppliedBinding: "view-binding"),
                TrustedGameFrame(mainFrame: true, matchesView: true, requestURL: URL(string: "gaffer://app/index.html?other=1"), originProtocol: "gaffer", originHost: "app", originPort: 0, suppliedBinding: "view-binding"),
                TrustedGameFrame(mainFrame: true, matchesView: true, requestURL: URL(string: "gaffer://app/index.html"), originProtocol: "gaffer", originHost: "app", originPort: 0, suppliedBinding: "another-view")
            ] { try fails("frame/view/origin/binding denial") { try invalid.validate(expectedBinding: "view-binding") }; checks += 1 }
            let bridgeMessage: [String: Any] = ["version": 1, "binding": "view-binding", "action": "read", "path": "/careers/1", "accountID": 1, "epoch": 0]
            _ = try ReadBridgeRequest(body: bridgeMessage, binding: "view-binding", configuration: config); checks += 1
            for (key, value) in [("action", "signIn" as Any), ("action", "POST"), ("path", "https://attacker.test/"), ("path", "/careers/1/loads"), ("accountID", true), ("accountID", 0), ("epoch", -1), ("epoch", 0.5), ("version", true), ("binding", "other-view"), ("headers", ["Cookie": "injected"]), ("method", "GET"), ("body", "injected"), ("path", String(repeating: "a", count: 3000))] {
                var invalid = bridgeMessage; invalid[key] = value
                try fails("bridge message denies malformed or privileged fields") { _ = try ReadBridgeRequest(body: invalid, binding: "view-binding", configuration: config) }; checks += 1
            }
            for action in ["status", "secureUUID"] {
                _ = try ReadBridgeRequest(body: ["version": 1, "binding": "view-binding", "action": action], binding: "view-binding", configuration: config); checks += 1
            }
            var jar = PrivateCookieJar()
            let response = HTTPURLResponse(url: config.applicationBase, statusCode: 200, httpVersion: nil, headerFields: ["sEt-CoOkIe": cookieHeader])!
            try jar.ingest(response, configuration: config)
            try require(try jar.csrfToken() == "token%3D", "XSRF is percent-decoded exactly once"); checks += 1
            let stored = try jar.session(configuration: config)
            try require(stored.httpOnly && stored.secure, "Foundation preserves session security flags"); checks += 1
            let encoded = try JSONEncoder().encode(stored)
            var restored = PrivateCookieJar()
            try restored.restore(JSONDecoder().decode(StoredCookie.self, from: encoded), configuration: config)
            try require(try restored.session(configuration: config).httpOnly, "HttpOnly survives persisted round trip"); checks += 1
            try fails("restored session does not restore XSRF") { _ = try restored.csrfToken() }; checks += 1
            try require(try jar.header(for: config.apiBase, configuration: config)?.contains("gaffer_session=session-a") == true, "Cookie header uses private session"); checks += 1
            for header in ["gaffer_session=x; Domain=attacker.test; Path=/; Secure; HttpOnly", "gaffer_session=x; Path=/other; Secure; HttpOnly", "gaffer_session=x; Path=/; HttpOnly", "gaffer_session=x; Path=/; Secure"] {
                try fails("invalid session cookie scope/security denied") { var copy = jar; try copy.ingest(HTTPURLResponse(url: config.applicationBase, statusCode: 200, httpVersion: nil, headerFields: ["Set-Cookie": header])!, configuration: config) }; checks += 1
            }
            let expires = "Wed, 09 Jun 2038 10:18:14 GMT"
            var dated = PrivateCookieJar()
            try dated.ingest(HTTPURLResponse(url: config.applicationBase, statusCode: 200, httpVersion: nil, headerFields: ["Set-Cookie": "gaffer_session=dated; Expires=\(expires); Path=/; Secure; HttpOnly, XSRF-TOKEN=date%253D; Expires=\(expires); Path=/; Secure"])!, configuration: config)
            try require(try dated.csrfToken() == "date%3D" && dated.session(configuration: config).httpOnly, "combined Expires cookie parsing"); checks += 1
            let firstID = try NativeSecureRandom.operationID(), secondID = try NativeSecureRandom.operationID()
            try require(firstID != secondID && firstID.range(of: "^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$", options: .regularExpression) != nil, "native secure UUID v4 provider"); checks += 1

            let client = SessionHTTPClient(configuration: config, protocolClasses: [TestProtocol.self])
            defer { client.close() }
            let store = MemoryStore()
            let broker = NativeSessionBroker(configuration: config, http: client, store: store)
            var paths: [String] = []
            TestProtocol.handler = { request in
                paths.append(request.url!.path)
                try require(request.value(forHTTPHeaderField: "Authorization") == nil, "no invented bearer/basic header")
                if request.url!.path == config.applicationBase.path { return (200, ["Set-Cookie": cookieHeader, "Content-Type": "text/html"], Data("<meta name='csrf-token' content='must-not-reach-script'>".utf8)) }
                if request.url!.path.hasSuffix("/auth/login") {
                    try require(request.value(forHTTPHeaderField: "X-XSRF-TOKEN") == "token%3D", "native XSRF header from cookie")
                    try require(request.value(forHTTPHeaderField: "Cookie")?.contains("gaffer_session=session-a") == true, "native private cookie reaches request")
                    return (200, ["Content-Type": "application/json", "Set-Cookie": "gaffer_session=session-b; Path=/; Secure; HttpOnly, XSRF-TOKEN=rotated%253D; Path=/; Secure", "X-Request-ID": "login-request"], json(["authenticated": true]))
                }
                if request.url!.path.hasSuffix("/auth/me") { return (200, ["Content-Type": "application/json"], json(identity)) }
                if request.url!.path.hasSuffix("/auth/logout") {
                    try require(request.value(forHTTPHeaderField: "X-XSRF-TOKEN") == "rotated%3D", "logout uses rotated CSRF")
                    return (200, ["Content-Type": "application/json"], json(["authenticated": false]))
                }
                if request.url!.path.hasSuffix("/careers") { return (200, ["Content-Type": "application/json", "Set-Cookie": "gaffer_session=session-c; Path=/; Secure; HttpOnly"], json(["careers": []])) }
                throw TestFailure.failed("unexpected request path: " + request.url!.path)
            }
            print("Native core policy/cookie checks passed; starting URLProtocol session flow.")
            let prepared = try await broker.perform(.bootstrap)
            try require(!String(data: prepared.body, encoding: .utf8)!.contains("must-not-reach-script"), "bootstrap HTML not exposed"); checks += 1
            print("URLProtocol bootstrap passed.")
            let signed = try await broker.perform(.signIn(email: "alpha@example.test", password: "transient-test-password"))
            let active = await broker.status()
            try require(active.account?.id == 1 && !active.domainWritesEnabled, "identity verified; domain writes remain disabled"); checks += 1
            let savedText = String(data: store.savedData!, encoding: .utf8)!
            try require(savedText.contains("session-b") && !savedText.contains("rotated") && !savedText.contains("transient-test-password"), "only session cookie persisted"); checks += 1
            try require(!signed.headers.keys.contains(where: { $0.lowercased() == "set-cookie" }) && !String(data: signed.body, encoding: .utf8)!.contains("session-b"), "safe reply cannot expose cookie headers"); checks += 1
            let read = try await broker.perform(.read(path: "/careers", accountID: 1, epoch: active.epoch))
            try require(store.record?.session.value == "session-c", "session rotation persists latest private credential"); checks += 1
            let savedSession = store.record!
            _ = try await broker.perform(.logout)
            let loggedOut = await broker.status()
            try require(loggedOut.account == nil && store.record == nil, "confirmed logout clears local store"); checks += 1
            try require(!(await broker.isCurrent(read)), "old-account read reply invalidated after logout"); checks += 1
            try require(paths == ["/game", "/game/api/v1/auth/login", "/game/api/v1/auth/me", "/game/api/v1/careers", "/game/api/v1/auth/logout"], "only existing routes; no automatic duplicate requests"); checks += 1
            // Each scenario uses a fresh private session and an actual Foundation URLProtocol.
            let jsonHeaders = ["Content-Type": "application/json"]
            let rejection = Data("{\"error\":{\"code\":\"rejected\",\"message\":\"Rejected\"}}".utf8)
            func makeBroker(_ memory: MemoryStore = MemoryStore()) -> NativeSessionBroker {
                NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config, protocolClasses: [TestProtocol.self]), store: memory)
            }
            func normal(_ request: URLRequest) -> (Int, [String: String], Data) {
                if request.url!.path == config.applicationBase.path { return (200, ["Set-Cookie": cookieHeader], Data()) }
                if request.url!.path.hasSuffix("/auth/me") { return (200, jsonHeaders, json(identity)) }
                return (200, jsonHeaders, json(["authenticated": request.url!.path.hasSuffix("/auth/login")]))
            }
            let faults: [(Int, [String: String], Data)] = [
                (500, jsonHeaders, rejection), (200, ["Content-Type": "text/html"], Data("unexpected".utf8)),
                (200, jsonHeaders, Data("{}".utf8)), (200, jsonHeaders, json(["authenticated": 1])),
                (200, jsonHeaders, json(["authenticated": "true"])),
                (200, ["Content-Type": "application/json", "Set-Cookie": "gaffer_session=bad; Path=/; Secure"], json(["authenticated": true]))
            ]
            for fault in faults {
                let subject = makeBroker(); var dispatches = 0
                TestProtocol.handler = { request in dispatches += 1; return request.httpMethod == "POST" ? fault : normal(request) }
                _ = try await subject.perform(.bootstrap)
                try await asyncFails(.unknownOutcome) { _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient")) }
                let state = await subject.status()
                try require(state.uncertainAuthentication && state.account == nil && dispatches == 2, "post-dispatch malformed/500/cookie failure locks without retry"); checks += 1
                try await asyncFails(.forbiddenRequest) { _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient")) }
                let cleared = try await subject.perform(.clearLocal)
                try require(!(await subject.status()).uncertainAuthentication && String(data: cleared.body, encoding: .utf8)!.contains("\"server_revocation_confirmed\":false"), "local reset permits fresh intent without claiming revoke"); checks += 1
                TestProtocol.handler = normal
                _ = try await subject.perform(.bootstrap)
                _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient"))
                try require((await subject.status()).account?.id == 1, "fresh deliberate sign-in after local reset"); checks += 1
                await subject.close()
            }
            for fault in [(500, jsonHeaders, rejection), (200, jsonHeaders, json(["authenticated": 0])), (200, jsonHeaders, json(["authenticated": "false"]))] {
                let subject = makeBroker(); TestProtocol.handler = normal
                _ = try await subject.perform(.bootstrap); _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient"))
                var dispatched = 0
                TestProtocol.handler = { _ in dispatched += 1; return fault }
                try await asyncFails(.unknownOutcome) { _ = try await subject.perform(.logout) }
                try require((await subject.status()).uncertainAuthentication && dispatched == 1, "logout 500/numeric/string boolean locks without retry"); checks += 1
                await subject.close()
            }
            for status in [401, 422] {
                let subject = makeBroker(); TestProtocol.handler = normal; _ = try await subject.perform(.bootstrap)
                TestProtocol.handler = { _ in (status, jsonHeaders, rejection) }
                let reply = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient"))
                let rejectedState = await subject.status()
                try require(reply.status == status && !rejectedState.uncertainAuthentication, "known auth rejection is explicit"); checks += 1
                await subject.close()
            }
            let preflight = makeBroker(); var noDispatch = 0
            TestProtocol.handler = { request in noDispatch += 1; return normal(request) }
            try await asyncFails(.bootstrapRequired) { _ = try await preflight.perform(.signIn(email: "alpha@example.test", password: "transient")) }
            let preflightState = await preflight.status()
            try require(noDispatch == 0 && !preflightState.uncertainAuthentication, "pre-dispatch failure releases gate without unknown outcome"); checks += 1
            await preflight.close()

            for saveFailure in [true, false] {
                let memory = MemoryStore(); let subject = makeBroker(memory); TestProtocol.handler = normal
                _ = try await subject.perform(.bootstrap)
                if saveFailure {
                    memory.failSave = true
                    try await asyncFails(.unknownOutcome) { _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient")) }
                } else {
                    _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient"))
                    memory.failClear = true
                    try await asyncFails(.unknownOutcome) { _ = try await subject.perform(.logout) }
                }
                let failedState = await subject.status()
                try require(failedState.account == nil && failedState.uncertainAuthentication, "secure-store failure never confirms auth transition"); checks += 1
                await subject.close()
            }
            for wrongAccount in [false, true] {
                let memory = MemoryStore(); memory.record = savedSession
                let subject = makeBroker(memory); var restoredRoot = false
                TestProtocol.handler = { request in
                    if request.url!.path == config.applicationBase.path {
                        restoredRoot = request.value(forHTTPHeaderField: "Cookie")?.contains("session-c") == true && request.value(forHTTPHeaderField: "Cookie")?.contains("XSRF") == false
                    }
                    if wrongAccount && request.url!.path.hasSuffix("/auth/me") { var other = identity; other["id"] = 2; return (200, jsonHeaders, json(other)) }
                    return normal(request)
                }
                if wrongAccount {
                    try await asyncFails(.accountMismatch) { _ = try await subject.perform(.restore) }
                    let mismatchState = await subject.status()
                    try require(memory.record == nil && mismatchState.account == nil, "wrong-account restoration clears local credential"); checks += 1
                } else {
                    _ = try await subject.perform(.restore)
                    try require((await subject.status()).account?.id == 1 && restoredRoot, "session-only restore bootstraps fresh CSRF and verifies saved account"); checks += 1
                    let current = await subject.status()
                    TestProtocol.handler = { _ in (500, jsonHeaders, rejection) }
                    let failedRead = try await subject.perform(.read(path: "/careers", accountID: 1, epoch: current.epoch))
                    let readState = await subject.status()
                    try require(failedRead.status == 500 && !readState.uncertainAuthentication, "read 500 is not an unknown authentication mutation"); checks += 1
                    _ = try await subject.perform(.clearLocal)
                    try await asyncFails(.staleReply) { _ = try await subject.perform(.read(path: "/careers", accountID: 1, epoch: current.epoch)) }; checks += 1
                }
                await subject.close()
            }
            for invalidHeader in ["gaffer_session=x; Domain=attacker.test; Path=/; Secure; HttpOnly", "gaffer_session=x; Path=/; Secure", "gaffer_session=x; Path=/; Secure; HttpOnly; Expires=Wed, 09 Jun 2021 10:18:14 GMT"] {
                let memory = MemoryStore()
                let parsed = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": invalidHeader], for: config.applicationBase)[0]
                memory.record = SavedSession(scope: config.scope, accountID: 1, session: StoredCookie(parsed))
                let subject = makeBroker(memory); var count = 0
                TestProtocol.handler = { request in count += 1; return normal(request) }
                try await asyncFails(.savedSessionInvalid) { _ = try await subject.perform(.restore) }
                try require(count == 0 && memory.record == nil, "persisted cookie is revalidated before network"); checks += 1
                await subject.close()
            }
            for status in [401, 403, 429, 500] {
                let subject = makeBroker(); TestProtocol.handler = normal
                _ = try await subject.perform(.bootstrap)
                TestProtocol.handler = { request in request.url!.path.hasSuffix("/auth/me") ? (status, jsonHeaders, rejection) : normal(request) }
                if status == 401 {
                    let reply = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient"))
                    let unauthenticated = await subject.status()
                    try require(reply.status == 401 && !unauthenticated.uncertainAuthentication, "definitive post-login unauthenticated identity clears local session")
                } else {
                    try await asyncFails(.unknownOutcome) { _ = try await subject.perform(.signIn(email: "alpha@example.test", password: "transient")) }
                    try require((await subject.status()).uncertainAuthentication, "failed post-login identity confirmation retains unknown auth")
                }
                checks += 1; await subject.close()
            }
            let lost = makeBroker(); TestProtocol.handler = normal
            _ = try await lost.perform(.bootstrap)
            var lostDispatches = 0
            TestProtocol.handler = { _ in lostDispatches += 1; throw URLError(.networkConnectionLost) }
            try await asyncFails(.unknownOutcome) { _ = try await lost.perform(.signIn(email: "alpha@example.test", password: "transient")) }
            try require((await lost.status()).uncertainAuthentication && lostDispatches == 1, "lost POST response locks without retry"); checks += 1
            await lost.close()

            let limitedConfig = try SessionConfiguration(applicationBase: config.applicationBase, sessionCookieName: config.sessionCookieName, maximumReplyBytes: 16)
            let limited = SessionHTTPClient(configuration: limitedConfig, protocolClasses: [TestProtocol.self])
            TestProtocol.handler = { _ in (200, ["Content-Type": "application/json"], Data(repeating: 65, count: 17)) }
            try await asyncFails(.responseTooLarge) { _ = try await limited.send(URLRequest(url: config.apiBase)) }; checks += 1
            limited.close()

            let concurrent = makeBroker()
            let entered = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0)
            TestProtocol.handler = { request in entered.signal(); _ = release.wait(timeout: .now() + 5); return normal(request) }
            let inFlight = Task { try await concurrent.perform(.bootstrap) }
            let didEnter = await Task.detached { waitForSignal(entered) }.value
            try require(didEnter, "test request entered Foundation transport")
            try await asyncFails(.busy) { _ = try await concurrent.perform(.clearLocal) }; checks += 1
            release.signal(); _ = try await inFlight.value
            try require(!(await concurrent.status()).busy, "gate releases after completed request"); checks += 1
            await concurrent.close()
            print("PASS native session core: \(checks) checks; Foundation URLProtocol and mock secure store. No actual WKWebView/Keychain/device or live HTTP acceptance.")
        } catch {
            print("FAIL native session core: \(error)")
            exit(1)
        }
    }
}
