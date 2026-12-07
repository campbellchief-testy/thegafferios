import Foundation

private enum Failure: Error { case check(String) }
private var checks = 0
private func check(_ value: Bool, _ name: String) throws { checks += 1; if !value { throw Failure.check(name) } }
private func signalReady(_ semaphore: DispatchSemaphore) -> Bool { semaphore.wait(timeout: .now() + 5) == .success }
private func fails(_ name: String, _ block: () async throws -> Void) async throws {
    do { try await block(); throw Failure.check(name) }
    catch is AppleAuthFailure { checks += 1 }
    catch is AppleDriverFailure { checks += 1 }
    catch is SessionFailure { checks += 1 }
}
private struct SecretFailure: Error, CustomStringConvertible { var description: String { "SECRET_PROVIDER_ERROR_CANARY" } }
private final class MemoryStore: SessionSecretStore {
    var record: SavedSession?
    var failSave = false
    var saveCount = 0
    var failOnSave: Int?
    func load(scope: String) -> SavedSession? { record }
    func save(_ record: SavedSession) throws { saveCount += 1; if failSave || saveCount == failOnSave { throw SessionFailure.secureStorageUnavailable }; self.record = record }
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
private let state = "__________________________________________8"
private let userID = "SYNTHETIC_APPLE_USER_ID_CANARY"
private let headers = ["Content-Type": "application/json"]
private let cookie = "gaffer_session=session-test; Path=/; Secure; HttpOnly; SameSite=Lax, XSRF-TOKEN=token%253D; Path=/; Secure; SameSite=Lax"
private func data(_ value: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: ["data": value, "meta": ["request_id": "synthetic-test"]]) }
private func normal(_ request: URLRequest) -> (Int, [String: String], Data) {
    switch request.url!.path {
    case "/", "": return (200, ["Content-Type": "text/html", "Set-Cookie": cookie], Data())
    case "/api/v1/auth/apple/challenges": return (201, headers, data(["challenge_id": "01234567-89ab-4cde-8f01-23456789abcd", "nonce": "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "state": state, "expires_at": ISO8601DateFormatter().string(from: Date().addingTimeInterval(300))]))
    case "/api/v1/auth/apple/exchange": return (200, headers, data(["authenticated": true, "account_id": 1]))
    case "/api/v1/auth/me": return (200, headers, data(["id": 1, "email": NSNull(), "role": "player", "account_state": "active"]))
    case "/api/v1/me/credits": return (200, headers, data(["balance": 37, "purchasable_debt": 0, "unlimited": false, "history": []]))
    default: return (404, headers, Data("{\"error\":{\"code\":\"not_found\",\"message\":\"Not found\"},\"meta\":{\"request_id\":\"synthetic-test\"}}".utf8))
    }
}
private func broker(_ store: MemoryStore = MemoryStore()) throws -> NativeSessionBroker {
    let config = try SessionConfiguration(applicationBase: URL(string: "https://fixture.invalid/")!, sessionCookieName: "gaffer_session", appleClientID: "synthetic.native")
    return NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config, protocolClasses: [TestProtocol.self]), store: store)
}
private actor Gate {
    var entered = false
    var continuation: CheckedContinuation<Void, Never>?
    func wait() async { entered = true; await withCheckedContinuation { continuation = $0 } }
    func enteredGate() async { while !entered { await Task.yield() } }
    func release() { continuation?.resume(); continuation = nil }
}
@MainActor private final class Presentation { var current = true }
@MainActor private final class Authorizer: NativeAppleAuthorizing {
    var isPresenting = false
    var cancelled = false
    var gate: Gate?
    var calls = 0
    func authorize(challenge: AppleChallenge) async throws -> NativeAppleAuthorization {
        calls += 1; isPresenting = true
        defer { isPresenting = false }
        if let gate { await gate.wait() }
        if cancelled { throw AppleDriverFailure.cancelled }
        let credential = try AppleCredential(state: state, identityToken: Data("header.payload.signature".utf8), authorizationCode: Data("SECRET_CODE_CANARY".utf8))
        return try NativeAppleAuthorization(credential: credential, userID: userID)
    }
    func cancel() { cancelled = true; isPresenting = false }
}
@MainActor private func flow(_ subject: NativeSessionBroker, authorizer: Authorizer? = nil, presentation: Presentation? = nil, client: String = "synthetic.native") async throws -> AppleAuthCoordinator {
    let authorizer = authorizer ?? Authorizer(); let presentation = presentation ?? Presentation()
    let driver = try NativeAppleSessionDriver(broker: subject, authorizer: authorizer, status: await subject.status(), clientID: client, scene: UUID()) { presentation.current }
    return AppleAuthCoordinator(driver: driver)
}

@main private struct Tests {
    @MainActor static func main() async throws {
        try check(!NativeAppleSceneEvent.inactive.invalidates(systemAuthorizationPresented: true), "system Apple sheet inactive remains valid")
        try check(NativeAppleSceneEvent.inactive.invalidates(systemAuthorizationPresented: false), "unrelated inactive loses active context")
        try check(NativeAppleSceneEvent.background.invalidates(systemAuthorizationPresented: true), "true background cancels even during authorization")
        try check(NativeAppleSceneEvent.lost.invalidates(systemAuthorizationPresented: true), "lost scene always cancels")
        try check(!NativeAppleSceneEvent.active.invalidates(systemAuthorizationPresented: false), "active scene may revalidate")
        let memory = MemoryStore(); let subject = try broker(memory); var exchanges = 0
        TestProtocol.handler = { request in if request.url!.path.hasSuffix("/apple/exchange") { exchanges += 1 }; return normal(request) }
        let authorization = Authorizer(); let coordinator = try await flow(subject, authorizer: authorization)
        var readiness = NativeAppleReadiness()
        try check(!readiness.permits(await subject.status()), "game hidden before provider/session/wallet")
        try await coordinator.signIn()
        let active = await subject.status()
        guard case .ready(_, let wallet) = await coordinator.state, let account = active.account else { throw Failure.check("ready") }
        try check(account.id == 1 && account.email == nil && wallet.balance == 37 && exchanges == 1 && authorization.calls == 1, "real broker/injected provider one exchange and server wallet")
        try check(memory.record?.appleUserID == userID && memory.record?.accountID == 1, "provider identifier scoped to confirmed app account")
        try check(try await subject.savedNativeAppleUserID() == userID, "native only binding available for restore")
        let statusJSON = String(data: try JSONEncoder().encode(active), encoding: .utf8)!
        try check(!statusJSON.contains(userID) && !statusJSON.contains("CODE_CANARY"), "provider identifier/credential never in JS status")
        try check(!readiness.permits(active), "verified identity alone not game readiness")
        readiness.accept(account: account, wallet: wallet, epoch: active.epoch, server: active.server)
        try check(readiness.permits(active), "provider plus identity plus wallet grants current game context")
        try check(!readiness.permits(NativeSessionStatus(server: active.server, account: account, busy: false, uncertainAuthentication: false, epoch: active.epoch + 1, domainWritesEnabled: false)), "new epoch invalidates game")
        try check(!readiness.permits(NativeSessionStatus(server: active.server, account: nil, busy: false, uncertainAuthentication: false, epoch: active.epoch, domainWritesEnabled: false)), "signout invalidates game")
        try check(!readiness.permits(NativeSessionStatus(server: "https://other.invalid/", account: account, busy: false, uncertainAuthentication: false, epoch: active.epoch, domainWritesEnabled: false)), "different server invalidates game")
        try await fails("wrong bind epoch") { try await subject.bindNativeAppleUserID("other", accountID: 1, expectedEpoch: active.epoch + 1) }
        try await fails("wrong bind account") { try await subject.bindNativeAppleUserID("other", accountID: 2, expectedEpoch: active.epoch) }
        try check(memory.record?.appleUserID == userID, "invalid binding leaves saved provider untouched")
        let savedJSON = try JSONEncoder().encode(memory.record!)
        let saved = try JSONDecoder().decode(SavedSession.self, from: savedJSON)
        try check(saved.appleUserID == userID, "private saved session provider ID roundtrip")
        var legacy = saved; legacy.appleUserID = nil
        try check(try JSONDecoder().decode(SavedSession.self, from: JSONEncoder().encode(legacy)).appleUserID == nil, "legacy sessions decode without fake Apple ID")
        await subject.close()

        let restoredBroker = try broker(memory); var restorePOSTs = 0; var providerChecks = 0
        TestProtocol.handler = { request in if request.httpMethod == "POST" { restorePOSTs += 1 }; return normal(request) }
        let restored = try await NativeAppleSessionRestore.restore(broker: restoredBroker, credentialState: { candidate in
            providerChecks += 1; try check(candidate == userID, "provider check receives native scoped ID"); return .authorized
        }, isCurrent: { true })
        try check(restored.account.id == 1 && restored.wallet.balance == 37 && providerChecks == 1 && restorePOSTs == 0, "fresh broker restore provider + free saved session reads only")
        try check(memory.record?.appleUserID == userID, "free reads preserve stored Apple binding")
        let revalidated = try await NativeAppleSessionRestore.restore(broker: restoredBroker, credentialState: { _ in .authorized }, isCurrent: { true })
        try check(revalidated.epoch == restored.epoch + 1 && revalidated.identityReply.epoch == revalidated.epoch && revalidated.account.id == 1 && revalidated.wallet.balance == 37, "current identity read preserves single epoch advance with fresh provider/wallet")
        try check(restorePOSTs == 0, "current identity/provider/wallet refresh is entirely free GET")
        _ = try await restoredBroker.perform(.clearLocal)
        let signedOut = await restoredBroker.status()
        try check(memory.record == nil && signedOut.account == nil, "explicit local signout clears scoped provider/session")
        await restoredBroker.close()

        for providerState in [NativeAppleCredentialState.revoked, .notFound, .transferred, .unknown] {
            let store = MemoryStore(); store.record = saved; let candidate = try broker(store); var requests = 0
            TestProtocol.handler = { request in requests += 1; return normal(request) }
            try await fails("revoked or unavailable binding cannot restore") {
                _ = try await NativeAppleSessionRestore.restore(broker: candidate, credentialState: { _ in providerState }, isCurrent: { true })
            }
            let rejected = await candidate.status()
            try check(requests == 0 && store.record == nil && rejected.account == nil, "revoked/notfound/transferred clear locally before wire")
            await candidate.close()
        }
        for malformed401 in [false, true] {
            let store = MemoryStore(); store.record = saved; let candidate = try broker(store); var posts = 0
            TestProtocol.handler = { request in
                if request.httpMethod == "POST" { posts += 1 }
                if request.url!.path.hasSuffix("/auth/me") {
                    return malformed401 ? (401, headers, Data("{\"error\":{},\"meta\":{\"request_id\":\"synthetic-test\"}}".utf8)) : (200, headers, Data("{\"data\":{\"id\":1,\"email\":null,\"role\":\"player\",\"account_state\":\"active\"}}".utf8))
                }
                return normal(request)
            }
            try await fails("Apple restore keeps strict wire metadata/error classification") { _ = try await NativeAppleSessionRestore.restore(broker: candidate, credentialState: { _ in .authorized }, isCurrent: { true }) }
            let result = await candidate.status()
            try check(result.account == nil && store.record?.appleUserID == userID && posts == 0, "malformed restore no identity publication/no false server revoke")
            await candidate.close()
        }
        let offlineStore = MemoryStore(); offlineStore.record = saved; let offline = try broker(offlineStore)
        do {
            _ = try await NativeAppleSessionRestore.restore(broker: offline, credentialState: { _ in throw SecretFailure() }, isCurrent: { true })
            throw Failure.check("offline failure")
        } catch let error as AppleDriverFailure { try check(error == .unavailable && !String(describing: error).contains("CANARY"), "provider errors sanitized") }
        try check(offlineStore.record?.appleUserID == userID, "provider outage retains recoverable saved session")
        await offline.close()
        let legacyStore = MemoryStore(); legacyStore.record = legacy; let legacyBroker = try broker(legacyStore)
        try await fails("password session not Apple fallback") { _ = try await NativeAppleSessionRestore.restore(broker: legacyBroker, credentialState: { _ in throw Failure.check("no provider for legacy") }, isCurrent: { true }) }
        await legacyBroker.close()

        let walletStore = MemoryStore(); let walletBroker = try broker(walletStore); var posts = 0; var walletFail = true
        TestProtocol.handler = { request in
            if request.url!.path.hasSuffix("/apple/exchange") { posts += 1 }
            if walletFail && request.url!.path.hasSuffix("/me/credits") { return (500, headers, Data("{\"error\":{\"code\":\"server_error\",\"message\":\"Safe\"},\"meta\":{\"request_id\":\"synthetic-test\"}}".utf8)) }
            return normal(request)
        }
        let walletFlow = try await flow(walletBroker)
        try await fails("postauth wallet failure") { try await walletFlow.signIn() }
        if case .authenticatedWalletUnavailable(let known) = await walletFlow.state { try check(known.id == 1, "identity retained independently of wallet") } else { throw Failure.check("wallet state") }
        let walletFailureStatus = await walletBroker.status()
        try check(walletStore.record?.appleUserID == userID && !NativeAppleReadiness().permits(walletFailureStatus), "no game context on wallet failure")
        walletFail = false; try await walletFlow.retryWallet()
        try check(posts == 1 && walletStore.record?.appleUserID == userID, "explicit free wallet retry no registration replay/binding loss")
        await walletBroker.close()

        for scenario in ["lostPresentation", "changedEpoch", "cancelledProvider"] {
            let candidate = try broker(); let authorizer = Authorizer(); let gate = Gate(); authorizer.gate = gate
            let presentation = Presentation(); let coordinator = try await flow(candidate, authorizer: authorizer, presentation: presentation); var posts = 0
            TestProtocol.handler = { request in if request.url!.path.hasSuffix("/apple/exchange") { posts += 1 }; return normal(request) }
            let pending = Task { try await coordinator.signIn() }; await gate.enteredGate()
            if scenario == "lostPresentation" { presentation.current = false }
            if scenario == "changedEpoch" { _ = try await candidate.perform(.bootstrap) }
            if scenario == "cancelledProvider" { authorizer.cancel(); await coordinator.cancel() }
            await gate.release()
            try await fails("stale/cancelled authorization") { try await pending.value }
            let stopped = await candidate.status()
            try check(posts == 0 && stopped.account == nil, "no late code submit " + scenario)
            await candidate.close()
        }
        let failedBindingStore = MemoryStore(); failedBindingStore.failOnSave = 2
        let failedBinding = try broker(failedBindingStore)
        TestProtocol.handler = normal
        let failedBindingFlow = try await flow(failedBinding)
        try await fails("provider binding storage failure") { try await failedBindingFlow.signIn() }
        let failedBindingStatus = await failedBinding.status()
        try check(failedBindingStatus.account == nil && failedBindingStatus.uncertainAuthentication && failedBindingStore.record?.appleUserID == nil, "binding storage failure hides auth and leaves no wrong provider association")
        await failedBinding.close()
        for cancel in [false, true] {
            let candidate = try broker(); let entered = DispatchSemaphore(value: 0); let release = DispatchSemaphore(value: 0)
            let presentation = Presentation(); var exchangeCalls = 0
            TestProtocol.handler = { request in
                if request.url!.path.hasSuffix("/apple/exchange") { exchangeCalls += 1; entered.signal(); _ = release.wait(timeout: .now() + 5) }
                return normal(request)
            }
            let coordinator = try await flow(candidate, presentation: presentation)
            let pending = Task { try await coordinator.signIn() }
            let dispatched = await Task.detached { signalReady(entered) }.value
            try check(dispatched, "exchange request entered before scene invalidation")
            presentation.current = false
            if cancel { await coordinator.cancel(); pending.cancel() }
            release.signal()
            try await fails("postdispatch scene loss") { try await pending.value }
            try check(await coordinator.state == .uncertainAuthentication, "postdispatch loss never claims registration rollback")
            let lost = await candidate.status()
            try check(exchangeCalls == 1 && !NativeAppleReadiness().permits(lost), "one dispatch no stale game hydration")
            await candidate.close()
        }
        let wrongClient = try broker(); var wrongClientRequests = 0
        TestProtocol.handler = { request in wrongClientRequests += 1; return normal(request) }
        let wrongFlow = try await flow(wrongClient, client: "wrong.client")
        try await fails("wrong configured client") { try await wrongFlow.signIn() }
        try check(wrongClientRequests == 0, "wrong client fails before native transport")
        await wrongClient.close()

        let cancelledStore = MemoryStore(); cancelledStore.record = saved; let cancelledRestore = try broker(cancelledStore); let cancelGate = Gate(); var cancelRequests = 0
        TestProtocol.handler = { request in cancelRequests += 1; return normal(request) }
        let cancelledRestoreTask = Task { try await NativeAppleSessionRestore.restore(broker: cancelledRestore, credentialState: { _ in await cancelGate.wait(); return .authorized }, isCurrent: { true }) }
        await cancelGate.enteredGate(); cancelledRestoreTask.cancel(); await cancelGate.release()
        try await fails("cancel restore while provider state pending") { _ = try await cancelledRestoreTask.value }
        try check(cancelRequests == 0 && cancelledStore.record?.appleUserID == userID, "cancelled provider check no app wire/no false revocation")
        await cancelledRestore.close()
        let staleStore = MemoryStore(); staleStore.record = saved; let stale = try broker(staleStore); let restoreGate = Gate()
        TestProtocol.handler = normal
        let restoreTask = Task { try await NativeAppleSessionRestore.restore(broker: stale, credentialState: { _ in await restoreGate.wait(); return .authorized }, isCurrent: { true }) }
        await restoreGate.enteredGate(); _ = try await stale.perform(.bootstrap); await restoreGate.release()
        try await fails("restore stale epoch") { _ = try await restoreTask.value }
        try check((await stale.status()).account == nil, "stale provider result cannot restore account")
        await stale.close()
        print("Native Apple session driver: \(checks) checks passed")
    }
}
