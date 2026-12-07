import Foundation

// Controlled local HTTP oracle only. Values stay in process memory and are never printed.
private final class ProbeStore: SessionSecretStore {
    var record: SavedSession?
    func load(scope: String) throws -> SavedSession? { record }
    func save(_ record: SavedSession) throws { self.record = record }
    func clear(scope: String) throws { record = nil }
}
private enum ProbeFailure: Error { case configuration, assertion }

@main
private struct LiveSessionProbe {
    static func main() async {
        var stage = "configuration"
        var checks: [[String: String]] = []
        func check(_ condition: Bool, _ name: String) throws {
            guard condition else { throw ProbeFailure.assertion }
            checks.append(["name": name, "result": "PASS"])
        }
        do {
            let env = ProcessInfo.processInfo.environment
            guard let baseText = env["GAFFER_PROBE_BASE"], let base = URL(string: baseText),
                  base.scheme == "http", base.host == "127.0.0.1", base.port != nil,
                  base.path == "/", base.user == nil, base.password == nil, base.query == nil, base.fragment == nil,
                  let cookieName = env["GAFFER_PROBE_COOKIE_NAME"], !cookieName.isEmpty,
                  let password = env["GAFFER_PROBE_PASSWORD"], !password.isEmpty else { throw ProbeFailure.configuration }
            let config = try SessionConfiguration(applicationBase: base, sessionCookieName: cookieName, allowDebugLoopbackHTTP: true)
            let store = ProbeStore()
            let broker = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config), store: store)
            let email = "alpha@session-probe.example.test"
            stage = "bootstrap"
            let bootstrap = try await broker.perform(.bootstrap)
            try check(bootstrap.status == 200 && !String(decoding: bootstrap.body, as: UTF8.self).contains("<"), "native bootstrap hides application HTML")
            stage = "incorrect-password"
            let incorrect = try await broker.perform(.signIn(email: email, password: try NativeSecureRandom.operationID()))
            let rejected = await broker.status()
            try check(incorrect.status == 422 && !rejected.uncertainAuthentication && rejected.account == nil, "incorrect password is explicit rejection")
            stage = "login"
            let login = try await broker.perform(.signIn(email: email, password: password))
            let signed = await broker.status()
            try check(login.status == 200 && signed.account?.email == email && signed.account?.role == "player", "real native CSRF login verifies active identity")
            try check(!signed.domainWritesEnabled && !signed.uncertainAuthentication, "domain writes remain disabled")
            guard let saved = store.record else { throw ProbeFailure.assertion }
            try check(saved.session.name == cookieName && saved.session.httpOnly && !saved.session.secure && saved.session.domain == "127.0.0.1" && saved.session.path == "/", "actual Foundation response preserves controlled cookie attributes")
            try check(saved.session.expiresAt.map { $0 > Date() && $0.timeIntervalSinceNow <= 7205 } == true, "actual Foundation parses session expiry")
            let encoded = try JSONEncoder().encode(saved)
            let savedText = String(decoding: encoded, as: UTF8.self)
            try check(!savedText.contains("XSRF-TOKEN") && !savedText.contains(password), "only session credential persisted in mock secure store")
            stage = "identity-read"
            let identity = try await broker.perform(.identity)
            let active = await broker.status()
            try check(identity.status == 200 && active.account?.id == saved.accountID, "explicit identity read preserves account")
            let library = try await broker.perform(.read(path: "/careers", accountID: saved.accountID, epoch: active.epoch))
            let envelope = try JSONSerialization.jsonObject(with: library.body) as? [String: Any]
            let data = envelope?["data"] as? [String: Any]
            try check(library.status == 200 && data?["careers"] is [Any], "owned career library uses free GET")
            try check(library.headers.keys.allSatisfy { ["content-type", "x-request-id"].contains($0.lowercased()) }, "script reply excludes cookie and session headers")
            guard let latest = store.record else { throw ProbeFailure.assertion }
            stage = "session-only-restore"
            let restoredStore = ProbeStore()
            restoredStore.record = try JSONDecoder().decode(SavedSession.self, from: JSONEncoder().encode(latest))
            let restored = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config), store: restoredStore)
            let restore = try await restored.perform(.restore)
            let restoredState = await restored.status()
            try check(restore.status == 200 && restoredState.account?.id == latest.accountID && restoredState.account?.email == email, "new URLSession restores session-only credential through fresh bootstrap and identity")
            stage = "logout"
            let logout = try await restored.perform(.logout)
            let loggedOut = await restored.status()
            try check(logout.status == 200 && loggedOut.account == nil && restoredStore.record == nil && !loggedOut.uncertainAuthentication, "real rotated CSRF logout clears confirmed local credential")
            stage = "revoked-original-session"
            let revoked = try await broker.perform(.identity)
            let revokedState = await broker.status()
            try check(revoked.status == 401 && revokedState.account == nil && store.record == nil, "logout invalidates original native session")
            stage = "revoked-saved-replay"
            let replayStore = ProbeStore(); replayStore.record = latest
            let replay = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config), store: replayStore)
            let replayReply = try await replay.perform(.restore)
            let replayState = await replay.status()
            try check(replayReply.status == 401 && replayState.account == nil && replayStore.record == nil, "revoked saved session cannot restore identity")
            await broker.close(); await restored.close(); await replay.close()
            let evidence: [String: Any] = ["result": "PASS", "checks": checks,
                "transport": "Actual native Foundation URLSession to explicitly configured isolated loopback Laravel HTTP server",
                "storage": "Mock memory secure store; no actual Keychain acceptance",
                "limits": ["No career mutations or credit loads", "No WebKit/SwiftUI/device acceptance", "No production TLS deployment proof", "Backend fixture expiry/suspension controls not invoked by this probe"],
                "secrets": "No passwords, cookie values, CSRF tokens, raw response bodies or session IDs emitted"]
            print(String(decoding: try JSONSerialization.data(withJSONObject: evidence, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self))
        } catch {
            // Never interpolate an arbitrary network error or response; it could contain secrets.
            let code = (error as? SessionFailure)?.rawValue ?? (error is ProbeFailure ? "probe_assertion_or_configuration" : "native_probe_failed")
            print("{\"result\":\"FAIL\",\"stage\":\"\(stage)\",\"code\":\"\(code)\"}")
            exit(1)
        }
    }
}
