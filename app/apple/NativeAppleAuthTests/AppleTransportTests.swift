import Foundation

private enum Failure: Error { case failed(String) }
private var checks = 0
private func check(_ value: Bool, _ label: String) throws { checks += 1; if !value { throw Failure.failed(label) } }
private func rejects(_ label: String, _ block: () throws -> Void) throws {
    do { try block(); throw Failure.failed(label) } catch is AppleAuthFailure { checks += 1 }
}
private func signalReady(_ semaphore: DispatchSemaphore) -> Bool { semaphore.wait(timeout: .now() + 5) == .success }
private func nativeFails(_ expected: NativeAppleFailure, _ block: () async throws -> Void) async throws {
    do { try await block(); throw Failure.failed("native failure " + expected.rawValue) }
    catch let error as NativeAppleFailure { try check(error == expected, "typed native failure") }
}
private final class MemoryStore: SessionSecretStore {
    var record: SavedSession?
    var failSave = false
    func load(scope: String) -> SavedSession? { record }
    func save(_ record: SavedSession) throws { if failSave { throw SessionFailure.secureStorageUnavailable }; self.record = record }
    func clear(scope: String) { record = nil }
}
private final class TestProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, [String: String], Data))!
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, headers, data) = try Self.handler(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data); client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}
private let headers = ["Content-Type": "application/json"]
private let cookie = "gaffer_session=session-test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"
private let nonce = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
private let state = "__________________________________________8"
private let challengeID = "01234567-89ab-4cde-8f01-23456789abcd"
private func data(_ value: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: ["data": value, "meta": ["request_id": "test-fixture"]]) }
private func challenge() -> Data { data(["challenge_id": challengeID, "nonce": nonce, "state": state, "expires_at": ISO8601DateFormatter().string(from: Date().addingTimeInterval(300))]) }
private func credential(state: String = state) throws -> AppleCredential { try AppleCredential(state: state, identityToken: Data("header.payload.signature".utf8), authorizationCode: Data("SECRET_CODE_CANARY".utf8)) }
private func error(_ code: String) -> Data { try! JSONSerialization.data(withJSONObject: ["error": ["code": code, "message": "Safe rejection"], "meta": ["request_id": "test-fixture"]]) }
private func configuration(apple: Bool = true) throws -> SessionConfiguration { try SessionConfiguration(applicationBase: URL(string: "https://fixture.invalid/Game/")!, sessionCookieName: "gaffer_session", appleClientID: apple ? "test.synthetic.native" : nil) }
private func broker(_ store: MemoryStore = MemoryStore(), apple: Bool = true) throws -> NativeSessionBroker {
    let config = try configuration(apple: apple)
    return NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config, protocolClasses: [TestProtocol.self]), store: store)
}
private func body(_ request: URLRequest) throws -> Data {
    if let data = request.httpBody { return data }
    guard let stream = request.httpBodyStream else { throw Failure.failed("missing body") }
    stream.open(); defer { stream.close() }
    var result = Data(); var buffer = [UInt8](repeating: 0, count: 1024)
    while stream.hasBytesAvailable {
        let count = stream.read(&buffer, maxLength: buffer.count)
        guard count >= 0 else { throw Failure.failed("body stream") }
        if count == 0 { break }
        result.append(contentsOf: buffer.prefix(count))
        guard result.count <= 16_384 else { throw Failure.failed("body bound") }
    }
    return result
}
private func normal(_ request: URLRequest) throws -> (Int, [String: String], Data) {
    switch request.url!.path {
    case "/Game": return (200, ["Content-Type": "text/html", "Set-Cookie": cookie], Data("private bootstrap".utf8))
    case "/Game/": return (200, ["Content-Type": "text/html", "Set-Cookie": cookie], Data("private bootstrap".utf8))
    case "/Game/api/v1/auth/apple/challenges":
        try check(request.httpMethod == "POST" && request.value(forHTTPHeaderField: "X-XSRF-TOKEN") == "token%3D", "preparation uses private cookies/once-decoded CSRF")
        try check(try JSONSerialization.jsonObject(with: body(request)) as? [String: String] == ["client_id": "test.synthetic.native"], "exact configured client body")
        return (201, headers, challenge())
    case "/Game/api/v1/auth/apple/exchange":
        let submitted = try body(request)
        let payload = try JSONSerialization.jsonObject(with: submitted) as! [String: String]
        try check(request.httpMethod == "POST" && submitted.count <= 16_384 && payload["challenge_id"] == challengeID && payload["state"] == state, "private exchange exact challenge/state")
        try check(payload["email"] == nil && payload["user"] == nil && payload["grant"] == nil, "no client grant/identity authority")
        return (200, headers, data(["authenticated": true, "account_id": 1]))
    case "/Game/api/v1/auth/me": return (200, headers, data(["id": 1, "email": NSNull(), "role": "player", "account_state": "active"]))
    case "/Game/api/v1/me/credits": return (500, headers, error("server_error"))
    default: throw Failure.failed("unexpected route")
    }
}
@main private struct Tests {
    static func main() async throws {
        for raw in ["{\"data\":{},\"data\":{}}", "{\"data\":{\"id\":1,\"i\\u0064\":2}}", "{\"data\":{\"rows\":[{\"x\":1,\"x\":1}]}}", "{\"data\":{\"id\":1e0}}", "{\"data\":{\"id\":1.0}}", "{\"data\":{\"id\":01}}", "{\"data\":{\"x\":\"\\uD800\"}}", "{\"data\":{}}junk", "{\"data\":{\"x\":true", "[1]", "null", "{\"data\":{},}"] {
            try rejects("raw grammar/duplicate/numeric") { _ = try AppleAuthWire.object(Data(raw.utf8), maximumBytes: 4096) }
        }
        try rejects("invalid UTF8") { _ = try AppleAuthWire.object(Data([0xff]), maximumBytes: 4096) }
        try rejects("raw response size before parsing") { _ = try AppleAuthWire.object(Data(repeating: 32, count: 4097), maximumBytes: 4096) }
        try rejects("bounded depth") { _ = try AppleAuthWire.object(Data(("{\"data\":" + String(repeating: "[", count: 64) + "0" + String(repeating: "]", count: 64) + "}").utf8), maximumBytes: 4096) }
        try rejects("wrong content type") { _ = try AppleAuthWire.envelope(data([:]), contentType: "text/html", maximumBytes: 4096) }
        for raw in ["{\"data\":{},\"error\":{}}", "{\"data\":[],\"meta\":{}}", "{\"data\":{},\"secret\":\"no\"}", "{\"data\":{},\"meta\":false}"] {
            try rejects("invalid envelope") { _ = try AppleAuthWire.envelope(Data(raw.utf8), contentType: "application/json", maximumBytes: 4096) }
        }
        for raw in ["{\"data\":{}}", "{\"data\":{},\"meta\":{\"request_id\":1}}", "{\"data\":{},\"meta\":{\"request_id\":\"bad value\"}}", "{\"data\":{},\"meta\":{\"request_id\":\"test\",\"extra\":true}}"] {
            try rejects("strict native ApiResponse metadata") { _ = try AppleAuthWire.envelope(Data(raw.utf8), contentType: "application/json", maximumBytes: 4096, requireMetadata: true) }
        }
        let parsed = try AppleAuthWire.object(Data("{\"data\":{\"quoted\":\"a\\\"b\\\\c\",\"flags\":[true,false,null],\"n\":-2},\"meta\":{\"request_id\":\"test\"}}".utf8), maximumBytes: 4096)
        try check(parsed["data"] is [String: Any], "valid escaped strings/arrays/integers")
        let config = try configuration()
        for method in ["GET", "POST"] {
            do { _ = try config.apiURL(path: "/auth/apple/exchange", method: method); throw Failure.failed("generic Apple forbidden") } catch is SessionFailure { checks += 1 }
        }
        let unconfigured = try broker(apple: false)
        try await nativeFails(.beforeDispatch) { _ = try await unconfigured.prepareNativeApple(expectedEpoch: 0) }
        await unconfigured.close()
        let memory = MemoryStore(); let subject = try broker(memory)
        TestProtocol.handler = normal
        _ = try await subject.perform(.bootstrap)
        let epoch = await subject.status().epoch
        let prepared = try await subject.prepareNativeApple(expectedEpoch: epoch)
        let preparedStatus = await subject.status()
        try check(prepared.id == challengeID && !preparedStatus.uncertainAuthentication, "challenge is auth preparation")
        let account = try await subject.signInWithApple(challengeID: prepared.id, credential: credential(), expectedEpoch: epoch)
        try check(account.id == 1 && account.email == nil && memory.record?.accountID == 1, "nullable identity verified and same private session stored")
        let status = await subject.status()
        let statusJSON = try JSONSerialization.jsonObject(with: JSONEncoder().encode(status)) as! [String: Any]
        try check((statusJSON["account"] as! [String: Any])["email"] is NSNull && !status.domainWritesEnabled && status.epoch == epoch + 1, "explicit null crosses safe status; game writes denied")
        let wallet = try await subject.perform(.read(path: "/me/credits", accountID: 1, epoch: status.epoch))
        let walletStatus = await subject.status()
        try check(wallet.status == 500 && walletStatus.account?.id == 1 && !walletStatus.uncertainAuthentication, "wallet failure preserves confirmed auth")
        TestProtocol.handler = { request in
            if request.url!.path.hasSuffix("/me/credits") { return (200, headers, data(["balance": 37, "purchasable_debt": 0, "unlimited": false, "history": []])) }
            return try normal(request)
        }
        let freshWallet = try await subject.readNativeAppleWallet(accountID: 1, expectedEpoch: status.epoch)
        try check(freshWallet.balance == 37 && freshWallet.history.isEmpty, "typed free wallet uses real returning amount")
        TestProtocol.handler = { request in
            if request.url!.path.hasSuffix("/me/credits") { return (500, headers, error("server_error")) }
            return try normal(request)
        }
        do { _ = try await subject.readNativeAppleWallet(accountID: 1, expectedEpoch: status.epoch); throw Failure.failed("wallet500") }
        catch is SessionFailure { checks += 1 }
        let typedWalletFailure = await subject.status()
        try check(typedWalletFailure.account?.id == 1 && !typedWalletFailure.uncertainAuthentication, "typedwallet500 keeps confirmed identity")
        try await nativeFails(.beforeDispatch) { _ = try await subject.signInWithApple(challengeID: challengeID, credential: credential(), expectedEpoch: epoch) }
        await subject.close()

        for scenario in ["lost", "json500", "forbidden", "rateLimited", "html", "duplicate", "numericBoolean", "numericID", "oversize", "wrongIdentity", "identity500", "identity401", "identityDuplicate", "identityOversize", "malformed401", "badCookie", "storeFailure"] {
            let storage = MemoryStore(); storage.failSave = scenario == "storeFailure"
            let candidate = try broker(storage); var attempts = 0
            TestProtocol.handler = { request in
                if request.url!.path.hasSuffix("/apple/exchange") {
                    attempts += 1
                    switch scenario {
                    case "lost": throw URLError(.networkConnectionLost)
                    case "json500": return (500, headers, error("server_error"))
                    case "forbidden": return (403, headers, error("forbidden"))
                    case "rateLimited": return (429, headers, error("too_many_requests"))
                    case "html": return (200, ["Content-Type": "text/html"], Data("not JSON".utf8))
                    case "duplicate": return (200, headers, Data("{\"data\":{\"authenticated\":true,\"account_id\":1,\"account_id\":2}}".utf8))
                    case "numericBoolean": return (200, headers, data(["authenticated": 1, "account_id": 1]))
                    case "numericID": return (200, headers, Data("{\"data\":{\"authenticated\":true,\"account_id\":1e0}}".utf8))
                    case "oversize": return (200, headers, Data(repeating: 32, count: 4097))
                    case "badCookie": return (200, ["Content-Type": "application/json", "Set-Cookie": "gaffer_session=x; Domain=attacker.invalid; Path=/; Secure; HttpOnly"], data(["authenticated": true, "account_id": 1]))
                    default: break
                    }
                }
                if request.url!.path.hasSuffix("/auth/me") {
                    if scenario == "wrongIdentity" { return (200, headers, data(["id": 2, "email": NSNull(), "role": "player", "account_state": "active"])) }
                    if scenario == "identity500" { return (500, headers, error("server_error")) }
                    if scenario == "identity401" { return (401, headers, error("unauthenticated")) }
                    if scenario == "identityDuplicate" { return (200, headers, Data("{\"data\":{\"id\":1,\"email\":null,\"role\":\"player\",\"account_state\":\"active\",\"i\\u0064\":2}}".utf8)) }
                    if scenario == "identityOversize" { return (200, headers, data(["id": 1, "email": NSNull(), "role": "player", "account_state": "active", "extra": String(repeating: "a", count: 4096)])) }
                    if scenario == "malformed401" { return (401, headers, Data("{\"error\":{}}".utf8)) }
                }
                return try normal(request)
            }
            _ = try await candidate.perform(.bootstrap); let captured = await candidate.status().epoch
            _ = try await candidate.prepareNativeApple(expectedEpoch: captured)
            try await nativeFails(.uncertain) { _ = try await candidate.signInWithApple(challengeID: challengeID, credential: credential(), expectedEpoch: captured) }
            let result = await candidate.status()
            try check(result.uncertainAuthentication && result.account == nil && attempts == 1, "postdispatch unknown locked " + scenario)
            try await nativeFails(.beforeDispatch) { _ = try await candidate.prepareNativeApple(expectedEpoch: result.epoch) }
            try check(attempts == 1, "no exchange autoretry " + scenario)
            await candidate.close()
        }
        for (status, code) in [(422, "apple_sign_in_failed"), (422, "validation_failed")] {
            let candidate = try broker(); var attempts = 0
            TestProtocol.handler = { request in
                if request.url!.path.hasSuffix("/apple/exchange") { attempts += 1; return (status, headers, error(code)) }
                return try normal(request)
            }
            _ = try await candidate.perform(.bootstrap); let captured = await candidate.status().epoch
            _ = try await candidate.prepareNativeApple(expectedEpoch: captured)
            try await nativeFails(.knownRejected) { _ = try await candidate.signInWithApple(challengeID: challengeID, credential: credential(), expectedEpoch: captured) }
            let result = await candidate.status()
            try check(!result.uncertainAuthentication && result.account == nil && attempts == 1, "normalized known rejection")
            try await nativeFails(.beforeDispatch) { _ = try await candidate.signInWithApple(challengeID: challengeID, credential: credential(), expectedEpoch: result.epoch) }
            await candidate.close()
        }
        let wrongState = try broker(); var exchangeAttempts = 0
        TestProtocol.handler = { request in if request.url!.path.hasSuffix("/apple/exchange") { exchangeAttempts += 1 }; return try normal(request) }
        _ = try await wrongState.perform(.bootstrap); let captured = await wrongState.status().epoch
        _ = try await wrongState.prepareNativeApple(expectedEpoch: captured)
        try await nativeFails(.beforeDispatch) { _ = try await wrongState.signInWithApple(challengeID: challengeID, credential: credential(state: nonce), expectedEpoch: captured) }
        let wrongStateStatus = await wrongState.status()
        try check(exchangeAttempts == 0 && !wrongStateStatus.uncertainAuthentication, "local state rejection before dispatch")
        await wrongState.close()
        for scenario in ["lostPreparation", "oversizePreparation", "staleEpoch"] {
            let candidate = try broker(); var preparations = 0
            TestProtocol.handler = { request in
                if request.url!.path.hasSuffix("/apple/challenges") {
                    preparations += 1
                    if scenario == "lostPreparation" { throw URLError(.networkConnectionLost) }
                    return (201, headers, Data(repeating: 32, count: 4097))
                }
                return try normal(request)
            }
            _ = try await candidate.perform(.bootstrap); let captured = await candidate.status().epoch
            do { _ = try await candidate.prepareNativeApple(expectedEpoch: scenario == "staleEpoch" ? captured + 1 : captured); throw Failure.failed("preparation should fail") }
            catch is NativeAppleFailure { checks += 1 }
            catch is SessionFailure { checks += 1 }
            catch is AppleAuthFailure { checks += 1 }
            let result = await candidate.status()
            try check(result.account == nil && !result.uncertainAuthentication && preparations == (scenario == "staleEpoch" ? 0 : 1), "preparationnever uncertain accountcommit")
            await candidate.close()
        }
        let pending = try broker(); let entered = DispatchSemaphore(value: 0); let release = DispatchSemaphore(value: 0)
        TestProtocol.handler = { request in
            if request.url!.path.hasSuffix("/apple/challenges") { entered.signal(); _ = release.wait(timeout: .now() + 5) }
            return try normal(request)
        }
        _ = try await pending.perform(.bootstrap); let pendingEpoch = await pending.status().epoch
        let pendingTask = Task.detached { try await pending.prepareNativeApple(expectedEpoch: pendingEpoch) }
        let enteredReady = await Task.detached { signalReady(entered) }.value
        try check(enteredReady, "pendingprepare entered network")
        try await nativeFails(.beforeDispatch) { _ = try await pending.prepareNativeApple(expectedEpoch: pendingEpoch) }
        do { _ = try await pending.perform(.clearLocal); throw Failure.failed("accountchange whilepending") }
        catch let failure as SessionFailure { try check(failure == .busy, "sharedadmission blocks localreset duringpreparation") }
        release.signal(); _ = try await pendingTask.value
        await pending.close()
        print("Apple auth wire/broker: \(checks) checks passed")
    }
}
