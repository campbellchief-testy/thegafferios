import Foundation

// This executable tests actual HTTP with memory-only credentials, never the app's Keychain or UI.
private final class WireStore: SessionSecretStore {
    var saved: SavedSession?
    func load(scope: String) throws -> SavedSession? { saved }
    func save(_ record: SavedSession) throws { saved = record }
    func clear(scope: String) throws { saved = nil }
}
private enum WireFailure: Error { case assertion, configuration }
@MainActor private final class WireAuthorizer: NativeAppleAuthorizing {
    let signer: NativeFixtureRSASigner
    var isPresenting: Bool { false }
    init(_ signer: NativeFixtureRSASigner) { self.signer = signer }
    func authorize(challenge: AppleChallenge) async throws -> NativeAppleAuthorization {
        try NativeAppleAuthorization(credential: signer.credential(challenge: challenge, now: Date()), userID: NativeSignedFixtureConfiguration.subject)
    }
    func cancel() {}
}

@main private struct SignedAppleWireProbe {
    @MainActor static func main() async {
        var stage = "configuration"
        var checks = [String]()
        func check(_ value: Bool, _ name: String) throws {
            guard value else { throw WireFailure.assertion }
            checks.append(name)
        }
        func payload(_ reply: BrokerReply) throws -> [String: Any] {
            guard reply.status == 200,
                  let object = try JSONSerialization.jsonObject(with: reply.body) as? [String: Any],
                  let data = object["data"] as? [String: Any] else { throw WireFailure.assertion }
            return data
        }
        do {
            let env = ProcessInfo.processInfo.environment
            guard let base = env["GAFFER_NATIVE_BASE"].flatMap(URL.init(string:)),
                  let cookie = env["GAFFER_NATIVE_COOKIE_NAME"],
                  let directory = env["GAFFER_WIRE_JOURNAL_DIRECTORY"] else { throw WireFailure.configuration }
            let config = try SessionConfiguration(applicationBase: base, sessionCookieName: cookie, allowDebugLoopbackHTTP: true, appleClientID: NativeSignedFixtureConfiguration.audience)
            guard let fixture = try NativeSignedFixtureConfiguration.parse(environment: env, configuration: config, bundleID: NativeSignedFixtureConfiguration.audience) else { throw WireFailure.configuration }
            let signer = try NativeFixtureRSASigner(der: fixture.privateDER)
            let store = WireStore()
            let broker = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config), store: store)
            stage = "signed-native-authentication"
            let driver = try NativeAppleSessionDriver(broker: broker, authorizer: WireAuthorizer(signer), status: await broker.status(), clientID: NativeSignedFixtureConfiguration.audience, scene: UUID(), presentationIsCurrent: { true })
            let coordinator = AppleAuthCoordinator(driver: driver)
            try await coordinator.signIn()
            guard case .ready(let account, let wallet) = await coordinator.state else { throw WireFailure.assertion }
            try check(account.id > 0 && account.email == nil, "actual native signed exchange verifies active nullable identity")
            try check(wallet.balance == 500, "actual new-account wallet starts at 500")
            try check(store.saved?.appleUserID == NativeSignedFixtureConfiguration.subject, "verified provider identifier bound in mock secure store")
            let status = await broker.status()
            let library = try payload(await broker.perform(.read(path: "/careers", accountID: account.id, epoch: status.epoch)))
            guard let careers = library["careers"] as? [[String: Any]], careers.count == 1,
                  let career = careers[0]["id"] as? Int else { throw WireFailure.assertion }
            try check(career > 0, "real fixture career belongs to authenticated account")
            stage = "single-action-native-load"
            let controller = NativeCareerLoadController(broker: broker, directory: URL(fileURLWithPath: directory))
            let access = try NativeLoadAccess(accountID: account.id, epoch: status.epoch, viewID: "controlled-wire-view", fences: [NativeLoadFence()])
            func request(_ action: CareerLoadAction) throws -> CareerLoadBridgeRequest {
                var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": status.epoch]
                if action != .status { body["careerID"] = career }
                return try CareerLoadBridgeRequest(body: body, binding: "wire")
            }
            let before = try await controller.perform(request(.status), access: access)
            try check(before.phase == "empty", "status creates no paid intent")
            let loaded = try await controller.perform(request(.begin), access: access)
            try check(loaded.phase == "confirmed" && loaded.canResume, "one native Load dispatch verifies receipt and acknowledges")
            let afterLoad = try await broker.readNativeAppleWallet(accountID: account.id, expectedEpoch: status.epoch)
            try check(afterLoad.balance == 499, "single native Load consumes exactly one credit")
            let resumed = try await controller.perform(request(.resume), access: access)
            try check(resumed.phase == "consumed" && resumed.career?.id == career && resumed.career?.version == 1, "free continuation reads the saved career")
            let reopened = NativeCareerLoadController(broker: broker, directory: URL(fileURLWithPath: directory))
            let restored = try await reopened.perform(request(.status), access: access)
            try check(restored.phase == "consumed" && restored.canResume, "fresh controller restores consumed journal without dispatch")
            let again = try await reopened.perform(request(.resume), access: access)
            try check(again.career?.id == career, "restored free continuation reads the same career")
            stage = "native-session-restore"
            let next = NativeSessionBroker(configuration: config, http: SessionHTTPClient(configuration: config), store: store)
            let identity = try await NativeAppleSessionRestore.restore(broker: next, credentialState: { _ in .authorized }, isCurrent: { true })
            try check(identity.account.id == account.id && identity.wallet.balance == 499, "fresh broker restores session and reads unchanged wallet")
            let fixtures = try payload(await next.perform(.read(path: "/careers/\(career)/football/fixtures", accountID: account.id, epoch: identity.epoch)))
            let rows = fixtures["fixtures"] as? [[String: Any]] ?? []
            try check(rows.contains { ($0["fixture_index"] as? Int) == -4 && ($0["playable"] as? Bool) == true }, "actual first-friendly remains available after load")
            stage = "native-first-friendly"
            guard let selectionText = env["GAFFER_WIRE_MATCH_SELECTION"],
                  let selectionData = selectionText.data(using: .utf8),
                  let selection = try JSONSerialization.jsonObject(with: selectionData) as? [String: Any],
                  let starting = selection["starting"] as? [Int], let bench = selection["bench"] as? [Int] else { throw WireFailure.configuration }
            let squad = try payload(await next.perform(.read(path: "/careers/\(career)/football/squad", accountID: account.id, epoch: identity.epoch)))
            let playerKeys = Set((squad["players"] as? [[String: Any]] ?? []).compactMap { $0["selection_key"] as? Int })
            try check(Set(starting + bench).isSubset(of: playerKeys), "controlled selection belongs to the actual public managed squad")
            let matchAccess = try NativeLoadAccess(accountID: account.id, epoch: identity.epoch, viewID: "controlled-match-view", fences: [NativeLoadFence()])
            func matchRequest(_ action: CareerMatchAction) throws -> CareerMatchBridgeRequest {
                var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                if action == .begin { body.merge(selection) { _, value in value } }
                return try CareerMatchBridgeRequest(body: body, binding: "wire")
            }
            let matchOwner = NativeFirstFriendlyController(broker: next, directory: URL(fileURLWithPath: directory))
            let matchBefore = try await matchOwner.perform(matchRequest(.status), access: matchAccess)
            try check(matchBefore.object["phase"] as? String == "empty", "match status begins empty without submission")
            let played = try await matchOwner.perform(matchRequest(.begin), access: matchAccess)
            try check(played.object["phase"] as? String == "confirmed" && played.object["canResume"] as? Bool == true, "original native match response reconciles receipt and compact summary before acknowledgement")
            let original = try await matchOwner.perform(matchRequest(.resume), access: matchAccess)
            guard let full = original.object["result"] as? [String: Any],
                  let report = full["match"] as? [String: Any],
                  let frames = report["frames"] as? [[String: Any]],
                  let homeGoals = report["home_goals"] as? Int, let awayGoals = report["away_goals"] as? Int else { throw WireFailure.assertion }
            try check(full["presentation"] as? String == "full" && full["resultingVersion"] as? Int == 2 && report["fixture_index"] as? Int == -4, "same native owner retains the actual original full report")
            try check(!frames.isEmpty, "actual native match retains spatial replay frames")
            let freshMatchOwner = NativeFirstFriendlyController(broker: next, directory: URL(fileURLWithPath: directory))
            let matchRestored = try await freshMatchOwner.perform(matchRequest(.status), access: matchAccess)
            try check(matchRestored.object["phase"] as? String == "confirmed", "fresh native owner restores acknowledged original match intent")
            let recovered = try await freshMatchOwner.perform(matchRequest(.resume), access: matchAccess)
            guard let compact = recovered.object["result"] as? [String: Any], let summary = compact["summary"] as? [String: Any] else { throw WireFailure.assertion }
            try check(compact["presentation"] as? String == "compact" && compact["resultingVersion"] as? Int == 2 && compact["match"] == nil, "fresh owner recovers actual compact summary without fabricated replay")
            try check(summary["home_goals"] as? Int == homeGoals && summary["away_goals"] as? Int == awayGoals, "full and recovered compact scores agree")
            let scope = try JournalScope(applicationBase: base, accountID: account.id, allowDebugLoopbackHTTP: true)
            let admission = try NativeCommandAdmission(directory: URL(fileURLWithPath: directory), scope: scope)
            guard let due = try admission.journeySource(careerID: career), let acknowledged = try admission.matchSnapshot() else { throw WireFailure.assertion }
            try check(due.phase == .due && due.intent == acknowledged.intent && due.acknowledgementRevision == acknowledged.revision, "actual per-career source retains the matching durable acknowledgement witness")
            try check(due.receipt.completed && due.receipt.effect?.homeGoals == homeGoals && due.receipt.effect?.awayGoals == awayGoals, "retained source binds the actual completed match outcome")
            let saved = try payload(await next.perform(.read(path: "/careers/\(career)", accountID: account.id, epoch: identity.epoch)))
            try check((saved["career"] as? [String: Any])?["version"] as? Int == 2, "exactly one match advances the saved career to version two")
            for suffix in ["/football/club", "/football/squad", "/football/divisions", "/football/fixtures", "/football/calendar", "/economy", "/living-career"] {
                _ = try payload(await next.perform(.read(path: "/careers/\(career)" + suffix, accountID: account.id, epoch: identity.epoch)))
            }
            try check(true, "all seven actual post-match club projections remain readable")
            let currentWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
            try check(currentWallet.balance == 499, "match and free report recovery preserve app credit balance 499")
            stage = "native-weekly-accounts"
            func weeklyRequest(_ action: CareerWeeklyAction) throws -> CareerWeeklyBridgeRequest {
                var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                if action == .begin { body["expected_version"] = 2 }
                return try CareerWeeklyBridgeRequest(body: body, binding: "wire")
            }
            let weeklyOwner = NativeWeeklyController(broker: next, directory: URL(fileURLWithPath: directory))
            let weeklyBefore = try await weeklyOwner.perform(weeklyRequest(.status), access: matchAccess)
            try check(weeklyBefore.object["phase"] as? String == "due", "witnessed source offers weekly accounts without dispatch")
            let settled = try await weeklyOwner.perform(weeklyRequest(.begin), access: matchAccess)
            try check(settled.object["phase"] as? String == "confirmed" && settled.object["canResume"] as? Bool == true, "explicit native weekly request verifies its receipt before acknowledgement")
            let weeklyResult = try await weeklyOwner.perform(weeklyRequest(.resume), access: matchAccess)
            guard let result = weeklyResult.object["result"] as? [String: Any], let accounts = result["accounts"] as? [String: Any],
                  let entries = accounts["entries"] as? [[String: Any]], !entries.isEmpty,
                  let opening = accounts["opening_balance_minor_units"] as? Int, let closing = accounts["closing_balance_minor_units"] as? Int else { throw WireFailure.assertion }
            try check(result["resultingVersion"] as? Int == 3 && accounts.count == 12, "native weekly continuation returns the actual twelve-field ledger at version three")
            var total = opening
            for row in entries {
                guard let amount = row["amount_minor_units"] as? Int, let balance = row["balance_minor_units"] as? Int else { throw WireFailure.assertion }
                total += amount
                try check(total == balance, "actual weekly ledger row preserves the balance chain")
            }
            let categories = entries.compactMap { $0["category"] as? String }
            try check(total == closing && ["wages", "gate-and-commercial", "television-income", "operating-costs"].allSatisfy { category in categories.filter { $0 == category }.count == 1 }, "actual weekly accounts include wages and income once")
            let freshWeekly = NativeWeeklyController(broker: next, directory: URL(fileURLWithPath: directory))
            let restoredWeekly = try await freshWeekly.perform(weeklyRequest(.status), access: matchAccess)
            try check(restoredWeekly.object["phase"] as? String == "confirmed", "fresh native weekly owner restores acknowledged accounts")
            let repeated = try await freshWeekly.perform(weeklyRequest(.resume), access: matchAccess)
            guard let repeatedAccounts = (repeated.object["result"] as? [String: Any])?["accounts"] as? [String: Any] else { throw WireFailure.assertion }
            try check(JSONSerialization.data(withJSONObject: accounts, options: [.sortedKeys]) == JSONSerialization.data(withJSONObject: repeatedAccounts, options: [.sortedKeys]), "free weekly recovery returns the same immutable accounts")
            guard let sourceAfter = try admission.journeySource(careerID: career), let weeklySource = try admission.weeklySource(careerID: career) else { throw WireFailure.assertion }
            try check(sourceAfter.phase == .settled && weeklySource.phase == .acknowledged && sourceAfter.weekly?.intentDigest == weeklySource.intent.digest, "actual weekly acknowledgement settles the retained per-career source")
            let afterWeekly = try payload(await next.perform(.read(path: "/careers/\(career)", accountID: account.id, epoch: identity.epoch)))
            try check((afterWeekly["career"] as? [String: Any])?["version"] as? Int == 3, "one native financial settlement advances the saved career once")
            let financialWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
            try check(financialWallet.balance == 499, "native weekly accounts and free recovery preserve 499 app credits")
            _ = try await next.perform(.logout)
            try check(store.saved == nil, "confirmed logout clears mock credential")
            await broker.close(); await next.close()
            let evidence: [String: Any] = ["result": "PASS", "checks": checks, "check_count": checks.count,
                "transport": "Actual native Security signer, session driver/coordinator, Foundation HTTP, shared load/match/weekly admission, native owners and durable journals against isolated Laravel",
                "limits": ["Memory-only secure store; no actual Keychain", "Synthetic signed Apple provider and credential-state callback", "Fresh controllers in one process; no process-kill/fault proof", "No WebKit/SwiftUI/Office rendering, watched replay, simulator UI or physical device", "No native club decisions or complete connected-career acceptance"]]
            print(String(decoding: try JSONSerialization.data(withJSONObject: evidence, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self))
        } catch {
            // Never interpolate arbitrary errors, credentials or response bodies.
            print("{\"result\":\"FAIL\",\"stage\":\"\(stage)\",\"code\":\"controlled_wire_failed\"}")
            exit(1)
        }
    }
}
