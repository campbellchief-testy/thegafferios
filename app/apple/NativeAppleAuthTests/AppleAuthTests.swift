import Foundation

private enum Failure: Error { case check(String) }
private var checks = 0
private func check(_ value: Bool, _ name: String) throws { checks += 1; if !value { throw Failure.check(name) } }
private func rejects(_ name: String, _ body: () throws -> Void) throws {
    do { try body(); throw Failure.check(name) } catch is AppleAuthFailure { checks += 1 }
}
private func asyncRejects(_ name: String, _ body: () async throws -> Void) async throws {
    do { try await body(); throw Failure.check(name) } catch is AppleAuthFailure { checks += 1 }
}
private let instant = Date(timeIntervalSince1970: 1_800_000_000)
private let nonce = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
private let state = "__________________________________________8"
private let challengeID = "01234567-89ab-4cde-8f01-23456789abcd"
private func challengeObject() -> [String: Any] {
    let formatter = ISO8601DateFormatter()
    return ["challenge_id": challengeID, "nonce": nonce, "state": state, "expires_at": formatter.string(from: instant.addingTimeInterval(300))]
}
private func accountObject(id: Int = 1) -> [String: Any] { ["id": id, "email": NSNull(), "role": "player", "account_state": "active"] }
private func walletObject(balance: Int = 37) -> [String: Any] { ["balance": balance, "purchasable_debt": 0, "unlimited": false, "history": [["type": "career_load", "amount": -1, "balance_after": balance, "reason": NSNull(), "created_at": "2026-12-07T10:00:00+00:00"]]] }
private func credential(state: String = state) throws -> AppleCredential { try AppleCredential(state: state, identityToken: Data("header.payload.signature".utf8), authorizationCode: Data("SECRET_CODE_CANARY".utf8)) }
private func context(epoch: Int = 1, scene: UUID = UUID(uuidString: "01234567-89AB-4CDE-8F01-23456789ABCD")!) throws -> AppleAuthContext { try AppleAuthContext(server: "https://fixture.invalid/Game/", clientID: "test.synthetic.native", epoch: epoch, scene: scene) }
private struct SecretError: Error, CustomStringConvertible { var description: String { "SECRET_ERROR_CANARY" } }
private actor Pause {
    private var entered = false
    private var continuation: CheckedContinuation<Void, Never>?
    func wait() async { entered = true; await withCheckedContinuation { continuation = $0 } }
    func waitForEntry() async { while !entered { await Task.yield() } }
    func release() { continuation?.resume(); continuation = nil }
}
private actor Driver: AppleAuthDriver {
    var captured = try! context()
    var signedOut = true
    var counts: [String: Int] = [:]
    var failureAt: String?
    var failure: Error = SecretError()
    var pausedAt: String?
    let pause = Pause()
    var wrongIdentity = false
    var wrongState = false
    var balance = 37
    func configure(failureAt: String? = nil, failure: Error = SecretError(), pausedAt: String? = nil, wrongIdentity: Bool = false, wrongState: Bool = false, balance: Int = 37) { self.failureAt = failureAt; self.failure = failure; self.pausedAt = pausedAt; self.wrongIdentity = wrongIdentity; self.wrongState = wrongState; self.balance = balance }
    func switchContext() throws { captured = try context(epoch: captured.epoch + 1) }
    func setSignedOut(_ value: Bool) { signedOut = value }
    func count(_ name: String) -> Int { counts[name, default: 0] }
    func currentContext() -> AppleAuthContext { captured }
    func isSignedOut() -> Bool { signedOut }
    private func step(_ name: String) async throws {
        counts[name, default: 0] += 1
        if pausedAt == name { await pause.wait() }
        if failureAt == name { throw failure }
    }
    func challenge(context: AppleAuthContext) async throws -> AppleChallenge { try await step("challenge"); return try AppleChallenge(object: challengeObject()) }
    func authorize(challenge: AppleChallenge, context: AppleAuthContext) async throws -> AppleCredential { try await step("authorize"); return try credential(state: wrongState ? nonce : state) }
    func exchange(challenge: AppleChallenge, credential: AppleCredential, context: AppleAuthContext) async throws -> AppleExchange { try await step("exchange"); return try AppleExchange(object: ["authenticated": true, "account_id": 1]) }
    func identity(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleAccount { try await step("identity"); return try AppleAccount(object: accountObject(id: wrongIdentity ? 2 : 1)) }
    func wallet(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleWallet { try await step("wallet"); return try AppleWallet(object: walletObject(balance: balance)) }
}

@main private struct Tests {
    static func main() async throws {
        let vectors = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
        for row in vectors["vectors"] as! [[String: Any]] {
            var object = challengeObject(); object["nonce"] = row["nonce"]
            let challenge = try AppleChallenge(object: object)
            try check(challenge.requestNonceSHA256 == row["request_nonce_sha256"] as? String, "shared nonce text digest")
            try check(challenge.requestNonceSHA256 != row["decoded_bytes_sha256_not_the_contract"] as? String, "not decoded-byte digest")
        }
        for (key, bad): (String, Any) in [("challenge_id", challengeID.uppercased()), ("challenge_id", "01234567-89ab-1cde-8f01-23456789abcd"), ("challenge_id", "01234567-89ab-4cde-7f01-23456789abcd"), ("nonce", nonce + "="), ("nonce", String(repeating: "A", count: 42) + "B"), ("state", "bad"), ("expires_at", "2026-12-07T10:00:00+00:00"), ("expires_at", true), ("expires_at", "2026-02-30T10:00:00Z"), ("expires_at", "2026-12-07T10:00:00Zjunk")] {
            var object = challengeObject(); object[key] = bad
            try rejects("invalid challenge " + key) { _ = try AppleChallenge(object: object) }
        }
        var extra = challengeObject(); extra["extra"] = true
        try rejects("challenge extra keys") { _ = try AppleChallenge(object: extra) }
        let challenge = try AppleChallenge(object: challengeObject())
        try rejects("exact expiration no leeway") { try challenge.requireLive(at: instant.addingTimeInterval(300)) }
        try challenge.requireLive(at: instant.addingTimeInterval(299)); checks += 1
        let validCredential = try credential()
        let exchange = try validCredential.exchangeObject(challenge: challenge, now: instant)
        try check(Set(exchange.keys) == Set(["challenge_id", "state", "identity_token", "authorization_code"]), "exact exchange body no email/subject/grant")
        try check(!String(describing: validCredential).contains("CANARY") && !String(reflecting: validCredential).contains("CANARY"), "credential descriptions redacted")
        try check(!String(reflecting: challenge).contains(state) && !String(describing: challenge).contains(nonce), "challenge descriptions redacted")
        try rejects("state mismatch") { _ = try credential(state: nonce).exchangeObject(challenge: challenge, now: instant) }
        for token in ["", "a.b", "a.b.c.d", "a.b.=", String(repeating: "a", count: 12_289), "a.b.\n"] {
            try rejects("invalid token") { _ = try AppleCredential(state: state, identityToken: Data(token.utf8), authorizationCode: Data("code".utf8)) }
        }
        for code in ["", "a\n", "a\u{7f}", String(repeating: "a", count: 1_025)] {
            try rejects("invalid code") { _ = try AppleCredential(state: state, identityToken: Data("a.b.c".utf8), authorizationCode: Data(code.utf8)) }
        }
        try rejects("invalid utf8") { _ = try AppleCredential(state: state, identityToken: Data([0xff]), authorizationCode: Data("code".utf8)) }
        try rejects("UTF8 profile byte bound") { _ = try AppleCredential(state: state, identityToken: Data("a.b.c".utf8), authorizationCode: Data("code".utf8), givenName: String(repeating: "é", count: 129)) }
        for invalid: Any in [1, 0, "true", NSNull()] {
            try rejects("strict auth boolean") { _ = try AppleExchange(object: ["authenticated": invalid, "account_id": 1]) }
        }
        for invalid: Any in [true, 0, -1, 1.0, "1", 9_007_199_254_740_992] {
            try rejects("strict safe account integer") { _ = try AppleExchange(object: ["authenticated": true, "account_id": invalid]) }
        }
        let account = try AppleAccount(object: accountObject())
        try check(account.email == nil && account.id == 1, "nullable profile valid")
        for (key, invalid): (String, Any) in [("email", true), ("email", ""), ("email", "not-address"), ("id", true), ("role", "owner"), ("account_state", "pending")] {
            var object = accountObject(); object[key] = invalid
            try rejects("invalid identity field") { _ = try AppleAccount(object: object) }
        }
        var missing = accountObject(); missing.removeValue(forKey: "email")
        try rejects("missing email distinct from null") { _ = try AppleAccount(object: missing) }
        var contact = accountObject(); contact["email"] = "relay@example.test"
        try check(try AppleAccount(object: contact).email == "relay@example.test", "optional contact")
        let wallet = try AppleWallet(object: walletObject())
        try check(wallet.balance == 37 && wallet.history[0].amount == -1 && wallet.history[0].reason == nil, "actual returning wallet/history")
        for balance in [0, 499, 500, -3] { try check(try AppleWallet(object: walletObject(balance: balance)).balance == balance, "wallet never requires 500") }
        for (key, invalid): (String, Any) in [("balance", true), ("balance", "500"), ("balance", 1.0), ("purchasable_debt", true), ("unlimited", 1), ("history", [1]), ("history", Array(repeating: (walletObject()["history"] as! [[String: Any]])[0], count: 51))] {
            var object = walletObject(); object[key] = invalid
            try rejects("invalid wallet field " + key) { _ = try AppleWallet(object: object) }
        }
        try rejects("two-field proposed wallet invalid") { _ = try AppleWallet(object: ["balance": 500, "unlimited": false]) }
        var multiline = walletObject(); var row = (multiline["history"] as! [[String: Any]])[0]; row["reason"] = "Admin\nreason"; multiline["history"] = [row]
        try check(try AppleWallet(object: multiline).history[0].reason == "Admin\nreason", "existing multiline reason preserved")

        for invalidDate in ["2026-02-30T10:00:00+00:00", "2026-12-07T10:00:00+00:00junk", "2026-12-07T25:00:00Z"] {
            var object = walletObject(); var entry = (object["history"] as! [[String: Any]])[0]; entry["created_at"] = invalidDate; object["history"] = [entry]
            try rejects("strict wallet timestamp") { _ = try AppleWallet(object: object) }
        }
        let good = Driver(); let coordinator = AppleAuthCoordinator(driver: good, now: { instant })
        try await coordinator.signIn()
        try check(await coordinator.state == .ready(account, wallet), "ready authoritative returning wallet")
        try check(await good.count("exchange") == 1, "one exchange")
        try await asyncRejects("signed-in no new exchange") { try await coordinator.signIn() }
        try check(await good.count("exchange") == 1, "no second exchange")
        for (stage, expected): (String, AppleAuthState) in [("challenge", .failedPreparation), ("authorize", .failedPreparation), ("exchange", .uncertainAuthentication), ("identity", .uncertainAuthentication), ("wallet", .authenticatedWalletUnavailable(account))] {
            let driver = Driver(); await driver.configure(failureAt: stage)
            let flow = AppleAuthCoordinator(driver: driver, now: { instant })
            do { try await flow.signIn(); throw Failure.check("must fail " + stage) }
            catch let error as AppleAuthFailure { try check(!String(describing: error).contains("CANARY"), "safe public error") }
            try check(await flow.state == expected, "stage-specific failure " + stage)
            try check(await driver.count("exchange") <= 1, "no automatic exchange retry")
        }
        for failure in [AppleDriverFailure.beforeDispatch, .knownRejected] {
            let driver = Driver(); await driver.configure(failureAt: "exchange", failure: failure)
            let flow = AppleAuthCoordinator(driver: driver, now: { instant })
            try await asyncRejects("known precommit") { try await flow.signIn() }
            try check(await flow.state == .knownRejected, "known rejection distinct")
        }
        let cancelled = Driver(); await cancelled.configure(failureAt: "authorize", failure: AppleDriverFailure.cancelled)
        let cancelledFlow = AppleAuthCoordinator(driver: cancelled, now: { instant })
        try await asyncRejects("provider cancel") { try await cancelledFlow.signIn() }
        let cancelledState = await cancelledFlow.state; let cancelledExchanges = await cancelled.count("exchange")
        try check(cancelledState == .cancelled && cancelledExchanges == 0, "cancel no exchange")
        for stage in ["challenge", "authorize", "exchange", "identity", "wallet"] {
            let driver = Driver(); await driver.configure(pausedAt: stage)
            let flow = AppleAuthCoordinator(driver: driver, now: { instant })
            let task = Task { try await flow.signIn() }
            await driver.pause.waitForEntry()
            try await asyncRejects("single pending attempt") { try await flow.signIn() }
            await flow.cancel(); await driver.pause.release()
            try await asyncRejects("cancel suspended result") { try await task.value }
            let expected: AppleAuthState = stage == "wallet" ? .authenticatedWalletUnavailable(account) : (["exchange", "identity"].contains(stage) ? .uncertainAuthentication : .cancelled)
            try check(await flow.state == expected, "cancel commitment boundary " + stage)
            if ["challenge", "authorize"].contains(stage) { try check(await driver.count("exchange") == 0, "cancel no dispatch") }
        }
        for stage in ["authorize", "exchange", "wallet"] {
            let driver = Driver(); await driver.configure(pausedAt: stage)
            let flow = AppleAuthCoordinator(driver: driver, now: { instant })
            let task = Task { try await flow.signIn() }; await driver.pause.waitForEntry()
            try await driver.switchContext(); await driver.pause.release()
            try await asyncRejects("stale context") { try await task.value }
            let expected: AppleAuthState = stage == "authorize" ? .failedPreparation : (stage == "exchange" ? .uncertainAuthentication : .signedOut)
            try check(await flow.state == expected, "stale body cannot hydrate " + stage)
        }
        let mismatch = Driver(); await mismatch.configure(wrongIdentity: true)
        let mismatchFlow = AppleAuthCoordinator(driver: mismatch, now: { instant })
        try await asyncRejects("identity mismatch") { try await mismatchFlow.signIn() }
        let mismatchState = await mismatchFlow.state; let mismatchWallets = await mismatch.count("wallet")
        try check(mismatchState == .uncertainAuthentication && mismatchWallets == 0, "wrong account no wallet")
        let badState = Driver(); await badState.configure(wrongState: true)
        let badFlow = AppleAuthCoordinator(driver: badState, now: { instant })
        try await asyncRejects("wrong credential state") { try await badFlow.signIn() }
        try check(await badState.count("exchange") == 0, "state rejection before dispatch")
        let expiredDriver = Driver(); let expired = AppleAuthCoordinator(driver: expiredDriver, now: { instant.addingTimeInterval(300) })
        try await asyncRejects("expired") { try await expired.signIn() }
        try check(await expiredDriver.count("authorize") == 0, "expired no provider")
        let retry = Driver(); await retry.configure(failureAt: "wallet")
        let retryFlow = AppleAuthCoordinator(driver: retry, now: { instant })
        try await asyncRejects("wallet unavailable") { try await retryFlow.signIn() }
        await retry.configure(balance: 499)
        try await retryFlow.retryWallet()
        let retriedWallet = try AppleWallet(object: walletObject(balance: 499))
        try check(await retryFlow.state == .ready(account, retriedWallet), "explicit free wallet retry")
        let retryExchanges = await retry.count("exchange"); let retryWallets = await retry.count("wallet")
        try check(retryExchanges == 1 && retryWallets == 2, "wallet retry never exchange")
        let retryCancel = Driver(); await retryCancel.configure(failureAt: "wallet")
        let retryCancelFlow = AppleAuthCoordinator(driver: retryCancel, now: { instant })
        try await asyncRejects("prepare wallet retry cancellation") { try await retryCancelFlow.signIn() }
        await retryCancel.configure(pausedAt: "wallet")
        let retryTask = Task { try await retryCancelFlow.retryWallet() }; await retryCancel.pause.waitForEntry()
        await retryCancelFlow.cancel(); await retryCancel.pause.release()
        try await asyncRejects("cancel explicit wallet retry") { try await retryTask.value }
        try check(await retryCancelFlow.state == .authenticatedWalletUnavailable(account), "read cancellation preserves confirmed identity")
        try check(await retryCancel.count("exchange") == 1, "read cancellation no exchange replay")
        let unauthorized = Driver(); await unauthorized.configure(failureAt: "wallet", failure: AppleDriverFailure.unauthenticated)
        let unauthorizedFlow = AppleAuthCoordinator(driver: unauthorized, now: { instant })
        try await asyncRejects("wallet definitive401") { try await unauthorizedFlow.signIn() }
        try check(await unauthorizedFlow.state == .signedOut, "definitive401 removes verified UI")
        print("Apple auth pure model: \(checks) checks passed")
    }
}
