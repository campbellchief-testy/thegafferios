import Foundation
import CoreFoundation
import CryptoKit
import Darwin

private enum ProbeFailure: String, Error { case configuration, assertion, unexpectedOutcome }
private enum ProbeMode: String { case exercise, attempt, confirm, `continue` }
private enum Scenario: String { case success, afterCommit = "after_commit", beforeForward = "before_forward", processResume = "process_resume" }
private final class MemorySecretStore: SessionSecretStore {
    private var value: SavedSession?
    func load(scope: String) throws -> SavedSession? { value }
    func save(_ record: SavedSession) throws { value = record }
    func clear(scope: String) throws { value = nil }
}
private actor ObservedPort: LoadSessionPort {
    let base: NativeCareerLoadPort
    var loads = 0, receipts = 0, freeReads = 0
    private var receiptStatus = "none"
    init(_ base: NativeCareerLoadPort) { self.base = base }
    func verifiedContext() async throws -> LoadSessionContext? { try await base.verifiedContext() }
    func dispatchLoad(_ intent: LoadIntent, permit: LoadDispatchPermit) async throws -> LoadDispatchOutcome {
        loads += 1; return try await base.dispatchLoad(intent, permit: permit)
    }
    func lookupReceipt(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data? {
        receipts += 1; receiptStatus = "pending"
        do {
            let data = try await base.lookupReceipt(intent, expected: expected)
            if let data, let decoded = try? LoadReceipt(data: data, matching: intent) {
                receiptStatus = decoded.completed ? "completed" : "not_observed"
            } else { receiptStatus = data == nil ? "absent" : "invalid" }
            return data
        } catch { receiptStatus = "failed"; throw error }
    }
    func readSavedCareer(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data {
        freeReads += 1; return try await base.readSavedCareer(intent, expected: expected)
    }
    func lastReceiptStatus() -> String { receiptStatus }
    func counts() -> [String: Int] { ["load_calls": loads, "receipt_calls": receipts, "free_continuation_calls": freeReads] }
}
private struct Options {
    let configPath: String; let scenario: Scenario; let mode: ProbeMode; let journalDirectory: URL; let stopAfter: String?
    init() throws {
        var values: [String: String] = [:]
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.count % 2 == 0 else { throw ProbeFailure.configuration }
        for index in stride(from: 0, to: args.count, by: 2) {
            guard ["--config", "--scenario", "--mode", "--journal-dir", "--stop-after"].contains(args[index]), values[args[index]] == nil else { throw ProbeFailure.configuration }
            values[args[index]] = args[index + 1]
        }
        guard let config = values["--config"], config.hasPrefix("/"), let scenario = values["--scenario"].flatMap({ Scenario(rawValue: $0) }),
              let mode = values["--mode"].flatMap({ ProbeMode(rawValue: $0) }), let directory = values["--journal-dir"], directory.hasPrefix("/") else { throw ProbeFailure.configuration }
        let stop = values["--stop-after"]
        if let stop {
            let expected = mode == .attempt ? "unknown" : mode == .confirm ? "confirmed" : mode == .continue ? "consumed" : ""
            guard scenario == .processResume, stop == expected, !expected.isEmpty else { throw ProbeFailure.configuration }
        }
        if scenario == .processResume { guard mode != .exercise else { throw ProbeFailure.configuration } }
        else { guard mode == .exercise, stop == nil else { throw ProbeFailure.configuration } }
        configPath = config; self.scenario = scenario; self.mode = mode
        journalDirectory = URL(fileURLWithPath: directory, isDirectory: true); stopAfter = stop
    }
}
private struct FixtureConfiguration {
    let native: SessionConfiguration; let accountID: Int; let careerID: Int; let email: String
    let key: String; let openingBalance: Int; let openingVersion: Int; let sha256: String
    init(_ options: Options) throws {
        let bytes = try Data(contentsOf: URL(fileURLWithPath: options.configPath))
        guard bytes.count <= 64 * 1024, let data = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let baseText = data["application_base"] as? String, let base = URL(string: baseText),
              base.scheme == "http", base.host == "127.0.0.1", base.port != nil, base.path == "/",
              base.user == nil, base.password == nil, base.query == nil, base.fragment == nil,
              data["api_base"] as? String == baseText + "api/v1/", let cookie = data["session_cookie_name"] as? String,
              let cases = data["scenarios"] as? [String: Any], let fixture = cases[options.scenario.rawValue] as? [String: Any],
              let account = integer(fixture["account_id"]), account > 0, let career = integer(fixture["career_id"]), career > 0,
              let opening = integer(fixture["opening_balance"]), opening == 2,
              let version = integer(fixture["opening_version"]), version > 0,
              let email = fixture["email"] as? String, email.hasSuffix("@session-probe.example.test"), email.utf8.count <= 254,
              let key = fixture["idempotency_key"] as? String else { throw ProbeFailure.configuration }
        native = try SessionConfiguration(applicationBase: base, sessionCookieName: cookie, allowDebugLoopbackHTTP: true)
        let scope = try JournalScope(applicationBase: base, accountID: account, allowDebugLoopbackHTTP: true)
        _ = try LoadIntent(scope: scope, careerID: career, idempotencyKey: key)
        accountID = account; careerID = career; self.email = email; self.key = key
        openingBalance = opening; openingVersion = version; sha256 = hash(bytes)
    }
}
private func integer(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
          number.doubleValue >= 0, number.doubleValue <= 9_007_199_254_740_991,
          number.doubleValue.rounded() == number.doubleValue else { return nil }; return number.intValue
}
private func hash(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
private func envelopeData(_ body: Data) throws -> [String: Any] {
    guard let object = try JSONSerialization.jsonObject(with: body) as? [String: Any], let data = object["data"] as? [String: Any] else { throw ProbeFailure.assertion }; return data
}
private func careerSummary(_ body: Data, fixture: FixtureConfiguration) throws -> [String: Any] {
    let data = try envelopeData(body)
    guard let career = data["career"] as? [String: Any], integer(career["id"]) == fixture.careerID,
          let version = integer(career["version"]), version == fixture.openingVersion,
          let state = data["state"] as? [String: Any] else { throw ProbeFailure.assertion }
    return ["career_id": fixture.careerID, "version": version, "state_sha256": hash(try JSONSerialization.data(withJSONObject: state, options: [.sortedKeys]))]
}

@main
private struct LivePortProbe {
    static func main() async {
        var stage = "configuration"
        do {
            let options = try Options(); let fixture = try FixtureConfiguration(options)
            guard let password = ProcessInfo.processInfo.environment["GAFFER_PROBE_PASSWORD"], !password.isEmpty, password.utf8.count <= 4096 else { throw ProbeFailure.configuration }
            let scope = try JournalScope(applicationBase: fixture.native.applicationBase, accountID: fixture.accountID, allowDebugLoopbackHTTP: true)
            let journal = try LoadJournal(directory: options.journalDirectory, scope: scope)
            let broker = NativeSessionBroker(configuration: fixture.native, http: SessionHTTPClient(configuration: fixture.native), store: MemorySecretStore())
            let port = ObservedPort(NativeCareerLoadPort(broker: broker, journal: journal))
            let flow = LoadFlow(journal: journal, port: port)
            var directReads = 0
            var checks: [String] = []
            var details: [String: Any] = [:]
            func check(_ value: Bool, _ label: String) throws { guard value else { throw ProbeFailure.assertion }; checks.append(label) }
            func publicRead(_ path: String) async throws -> Data {
                guard let before = try await port.verifiedContext() else { throw ProbeFailure.assertion }
                directReads += 1
                let reply = try await broker.perform(.read(path: path, accountID: before.scope.accountID, epoch: before.epoch))
                guard reply.status == 200, try await port.verifiedContext() == before, reply.epoch == before.epoch else { throw ProbeFailure.assertion }
                return reply.body
            }
            func wallet() async throws -> [String: Any] {
                let data = try envelopeData(await publicRead("/me/credits"))
                guard let balance = integer(data["balance"]), let flag = data["unlimited"] as? NSNumber,
                      CFGetTypeID(flag) == CFBooleanGetTypeID(), !flag.boolValue else { throw ProbeFailure.assertion }
                return ["balance": balance, "unlimited": false, "source": "fresh authenticated GET /me/credits"]
            }
            stage = "fresh-authentication"
            _ = try await broker.perform(.bootstrap)
            let login = try await broker.perform(.signIn(email: fixture.email, password: password))
            let identity = await broker.status()
            try check(login.status == 200 && identity.account?.id == fixture.accountID && identity.account?.email == fixture.email && !identity.uncertainAuthentication, "fresh active fixture identity verified through relay")
            try check(!identity.domainWritesEnabled, "app/game capability remains disabled")
            let original = try LoadIntent(scope: scope, careerID: fixture.careerID, idempotencyKey: fixture.key)

            if options.mode == .exercise || options.mode == .attempt {
                stage = "fresh-journal-and-public-baseline"
                try check(try await journal.snapshot() == nil, "scenario uses a fresh independent journal")
                let openingWallet = try await wallet()
                try check(openingWallet["balance"] as? Int == fixture.openingBalance, "known opening credits read publicly")
                details["opening_wallet"] = openingWallet
                details["opening_career"] = try careerSummary(await publicRead("/careers/\(fixture.careerID)"), fixture: fixture)
                stage = "one-native-load-attempt"
                var received = false
                do { _ = try await flow.attemptNewLoad(careerID: fixture.careerID, idempotencyKey: fixture.key); received = true }
                catch { /* Only the durable public-operation state below can establish the expected unknown outcome. */ }
                guard let pending = try await journal.snapshot() else { throw ProbeFailure.assertion }
                try check(pending.phase == .unknown && pending.intent == original && pending.blocksNewIntent, "one exact native intent remains pending until receipt acknowledgement")
                try check(received == (options.scenario == .success), "armed response loss is observed without fabricated POST success")
                let auth = await broker.status()
                try check(auth.account?.id == fixture.accountID && !auth.uncertainAuthentication, "domain loss does not become authentication uncertainty")
                details["load_response_received"] = received
            }
            if options.scenario == .beforeForward {
                stage = "nonterminal-negative-receipt"
                var observedNegative = false
                do { _ = try await flow.observeReceipt() }
                catch JournalFailure.receiptRequired { observedNegative = true }
                let observedStatus = await port.lastReceiptStatus()
                try check(observedNegative && observedStatus == "not_observed", "strictly validated public not_observed receipt remains nonterminal")
                details["public_receipt_status"] = observedStatus
                var blocked = false
                do { _ = try await flow.continueWithoutCharge() }
                catch LoadFlowFailure.unresolved { blocked = true }
                let unresolved = try await journal.snapshot()
                try check(blocked && unresolved?.phase == .unknown, "negative receipt cannot continue or release pending intent")
                let currentWallet = try await wallet()
                try check(currentWallet["balance"] as? Int == fixture.openingBalance, "fresh wallet retains opening credits while journal remains unresolved")
                details["current_wallet"] = currentWallet
            } else if options.mode == .exercise || options.mode == .confirm {
                stage = "public-receipt-observation"
                guard let pending = try await journal.snapshot(), pending.phase == .unknown, pending.intent == original else { throw ProbeFailure.assertion }
                let receipt = try await flow.observeReceipt()
                try check(await port.lastReceiptStatus() == "completed", "actual receipt data validates as completed for the exact intent")
                details["public_receipt_status"] = await port.lastReceiptStatus()
                try check(try await journal.snapshot()?.phase == .unknown, "successful public receipt alone does not acknowledge")
                stage = "explicit-test-acknowledgement"
                let confirmed = try await flow.acknowledge(receipt)
                try check(confirmed.phase == .confirmed && confirmed.resolution?.completed == true, "deliberate latest receipt acknowledgement is durable")
                details["historical_balance_after_load"] = confirmed.resolution?.effect?.balanceAfterLoad
            }
            if options.mode == .continue || (options.mode == .exercise && options.scenario != .beforeForward) {
                stage = "explicit-free-continuation"
                guard let before = try await journal.snapshot(), [.confirmed, .consumed].contains(before.phase), before.intent == original else { throw ProbeFailure.assertion }
                let free = try await flow.continueWithoutCharge()
                details["continued_career"] = try careerSummary(free.responseData, fixture: fixture)
                let after = try await journal.snapshot()
                try check(after?.phase == .consumed && after?.intent == original, "free continuation consumed without another load")
                details["historical_balance_after_load"] = after?.resolution?.effect?.balanceAfterLoad
                let currentWallet = try await wallet()
                try check(currentWallet["balance"] as? Int == fixture.openingBalance - 1, "fresh wallet observes exactly one paid debit")
                details["current_wallet"] = currentWallet
                checks.append("current wallet read separately from historical receipt balance")
            }
            stage = "sanitized-evidence"
            guard let final = try await journal.snapshot(), final.intent == original else { throw ProbeFailure.assertion }
            let counts = await port.counts()
            let expectedLoads = (options.mode == .attempt || options.mode == .exercise) ? 1 : 0
            let expectedReceipts = (options.mode == .exercise || options.mode == .confirm) ? 1 : 0
            let expectedFree = (options.mode == .continue || (options.mode == .exercise && options.scenario != .beforeForward)) ? 1 : 0
            try check(counts == ["load_calls": expectedLoads, "receipt_calls": expectedReceipts, "free_continuation_calls": expectedFree], "exact logical load/receipt/free counts match explicit mode; wire counts remain independent")
            let auth = await broker.status()
            var evidence: [String: Any] = ["result": "PASS", "scenario": options.scenario.rawValue, "mode": options.mode.rawValue,
                "phase": final.phase.rawValue, "journal_revision": final.revision, "observation_generation": final.observationGeneration,
                "account_id": fixture.accountID, "career_id": fixture.careerID, "intent_sha256": final.intent.digest,
                "configuration_sha256": fixture.sha256, "context_epoch": auth.epoch, "checks": checks, "logical_port_calls": counts,
                "direct_public_read_calls": directReads, "details": details,
                "actor": "Native Foundation URLSession/private port/real durable journal; coordinator supplies controlled relay/backend",
                "wire_attempts": "Must be independently counted by the relay; logical calls do not establish wire count",
                "auth_storage": "Memory-only mock secret store; each process freshly authenticates; no cookie/password file or Keychain proof",
                "gates": ["No app/PlayerGame/WebKit write exposure", "No actual Keychain/trusted-frame/device/production-TLS acceptance"],
                "secrets": "No password/cookie/XSRF/session ID/raw body/save emitted"]
            if let stop = options.stopAfter {
                try check(final.phase.rawValue == stop, "explicit process interruption boundary matches durable phase")
                evidence["checks"] = checks; evidence["planned_termination"] = "SIGKILL after durable " + stop
            }
            let output = try JSONSerialization.data(withJSONObject: evidence, options: [.prettyPrinted, .sortedKeys])
            FileHandle.standardOutput.write(output); FileHandle.standardOutput.write(Data("\n".utf8))
            if options.stopAfter != nil { fflush(stdout); kill(getpid(), SIGKILL); _exit(4) }
            await broker.close()
        } catch {
            let code: String
            if let error = error as? ProbeFailure { code = error.rawValue }
            else if let error = error as? SessionFailure { code = error.rawValue }
            else if let error = error as? JournalFailure { code = error.rawValue }
            else if let error = error as? LoadFlowFailure { code = error.rawValue }
            else { code = "native_wire_probe_failed" }
            let result = ["result": "FAIL", "stage": stage, "code": code]
            let data = try! JSONSerialization.data(withJSONObject: result, options: [.sortedKeys])
            FileHandle.standardOutput.write(data); FileHandle.standardOutput.write(Data("\n".utf8)); exit(1)
        }
    }
}
