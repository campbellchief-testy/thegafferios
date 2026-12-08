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
            let journey = env["GAFFER_WIRE_JOURNEY_FIXTURE"] == "FIX-J02-v1"
            let secondFriendly = env["GAFFER_WIRE_NEXT_FRIENDLY"] == "1"
            guard !secondFriendly || journey else { throw WireFailure.configuration }
            let openingVersion = journey ? 2 : 1
            let matchVersion = openingVersion + 1
            let weeklyVersion = matchVersion + 1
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
            try check(resumed.phase == "consumed" && resumed.career?.id == career && resumed.career?.version == openingVersion, "free continuation reads the saved career")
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
                if action == .begin { body.merge(selection) { _, value in value }; body["expected_version"] = openingVersion }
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
            try check(full["presentation"] as? String == "full" && full["resultingVersion"] as? Int == matchVersion && report["fixture_index"] as? Int == -4, "same native owner retains the actual original full report")
            try check(!frames.isEmpty, "actual native match retains spatial replay frames")
            let freshMatchOwner = NativeFirstFriendlyController(broker: next, directory: URL(fileURLWithPath: directory))
            let matchRestored = try await freshMatchOwner.perform(matchRequest(.status), access: matchAccess)
            try check(matchRestored.object["phase"] as? String == "confirmed", "fresh native owner restores acknowledged original match intent")
            let recovered = try await freshMatchOwner.perform(matchRequest(.resume), access: matchAccess)
            guard let compact = recovered.object["result"] as? [String: Any], let summary = compact["summary"] as? [String: Any] else { throw WireFailure.assertion }
            try check(compact["presentation"] as? String == "compact" && compact["resultingVersion"] as? Int == matchVersion && compact["match"] == nil, "fresh owner recovers actual compact summary without fabricated replay")
            try check(summary["home_goals"] as? Int == homeGoals && summary["away_goals"] as? Int == awayGoals, "full and recovered compact scores agree")
            let scope = try JournalScope(applicationBase: base, accountID: account.id, allowDebugLoopbackHTTP: true)
            let admission = try NativeCommandAdmission(directory: URL(fileURLWithPath: directory), scope: scope)
            guard let due = try admission.journeySource(careerID: career), let acknowledged = try admission.matchSnapshot() else { throw WireFailure.assertion }
            try check(due.phase == .due && due.intent == acknowledged.intent && due.acknowledgementRevision == acknowledged.revision, "actual per-career source retains the matching durable acknowledgement witness")
            try check(due.receipt.completed && due.receipt.effect?.homeGoals == homeGoals && due.receipt.effect?.awayGoals == awayGoals, "retained source binds the actual completed match outcome")
            let saved = try payload(await next.perform(.read(path: "/careers/\(career)", accountID: account.id, epoch: identity.epoch)))
            try check((saved["career"] as? [String: Any])?["version"] as? Int == matchVersion, "exactly one match advances the saved career by one version")
            for suffix in ["/football/club", "/football/squad", "/football/divisions", "/football/fixtures", "/football/calendar", "/economy", "/living-career"] {
                _ = try payload(await next.perform(.read(path: "/careers/\(career)" + suffix, accountID: account.id, epoch: identity.epoch)))
            }
            try check(true, "all seven actual post-match club projections remain readable")
            let currentWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
            try check(currentWallet.balance == 499, "match and free report recovery preserve app credit balance 499")
            stage = "native-weekly-accounts"
            func weeklyRequest(_ action: CareerWeeklyAction) throws -> CareerWeeklyBridgeRequest {
                var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                if action == .begin { body["expected_version"] = matchVersion }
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
            try check(result["resultingVersion"] as? Int == weeklyVersion && accounts.count == 12, "native weekly continuation returns the actual twelve-field ledger at next saved version")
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
            try check((afterWeekly["career"] as? [String: Any])?["version"] as? Int == weeklyVersion, "one native financial settlement advances the saved career once")
            let financialWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
            try check(financialWallet.balance == 499, "native weekly accounts and free recovery preserve 499 app credits")
            if journey {
                stage = "native-explicit-club-decisions"
                func read(_ suffix: String) async throws -> [String: Any] {
                    try payload(await next.perform(.read(path: "/careers/\(career)" + suffix, accountID: account.id, epoch: identity.epoch)))
                }
                let economy = try await read("/economy")
                guard let contracts = economy["squad_contracts"] as? [[String: Any]],
                      let expired = contracts.first(where: { row in
                          (row["age"] as? Int ?? 0) >= 18 && (row["renewal"] as? [String: Any])?["expired"] as? Bool == true
                      }), let player = expired["selection_key"] as? Int else { throw WireFailure.assertion }
                try check(player == 0, "actual controlled expired senior target selection key includes zero")
                let living = try await read("/living-career")
                guard let youth = living["youth"] as? [String: Any], let trialists = youth["trialists"] as? [[String: Any]],
                      let trialist = trialists.first(where: { ($0["review_pending"] as? Bool) == true && ($0["trial_matches_remaining"] as? Int ?? 0) > 0 }),
                      let trialistKey = trialist["trialist_key"] as? String else { throw WireFailure.assertion }
                try check(youth["pending_review_count"] as? Int == 1, "actual public academy presents one explicit pending review")
                let decisionOwner = NativeDecisionController(broker: next, directory: URL(fileURLWithPath: directory))
                func decisionRequest(_ action: CareerDecisionAction, command: [String: Any] = [:]) throws -> CareerDecisionBridgeRequest {
                    var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                    body.merge(command) { _, value in value }
                    return try CareerDecisionBridgeRequest(body: body, binding: "wire")
                }
                func explicitDecision(_ command: [String: Any], version: Int, outcome: String) async throws -> [String: Any] {
                    let reply = try await decisionOwner.perform(decisionRequest(.begin, command: command), access: matchAccess)
                    try check(reply.object["phase"] as? String == "confirmed", "explicit native decision dispatch verifies and acknowledges original receipt")
                    let resumed = try await decisionOwner.perform(decisionRequest(.resume), access: matchAccess)
                    guard let result = resumed.object["result"] as? [String: Any], let effect = result["decision"] as? [String: Any] else { throw WireFailure.assertion }
                    try check(result["resultingVersion"] as? Int == version && effect.count == 17, "native decision returns exact seventeen-field historical effect and expected next version")
                    let actual = (effect["contract_outcome"] as? [String: Any])?["status"] as? String ?? effect["academy_outcome"] as? String
                    try check(actual == outcome, "actual explicit decision outcome is " + outcome)
                    return effect
                }
                let rejection = try await explicitDecision(["decisionAction": "renew", "expected_version": 4, "player_key": player, "weekly_wage_minor_units": 1, "years": 3, "signing_fee_minor_units": 0], version: 5, outcome: "rejected")
                try check((rejection["ledger_entries"] as? [[String: Any]])?.isEmpty == true && rejection["cash_before_minor_units"] as? Int == rejection["cash_after_minor_units"] as? Int, "rejected renewal commits one attempt without a fee")
                let quoted = try await read("/economy")
                guard let quotedContracts = quoted["squad_contracts"] as? [[String: Any]],
                      let quotedPlayer = quotedContracts.first(where: { $0["selection_key"] as? Int == player }),
                      let quote = quotedPlayer["renewal"] as? [String: Any] else { throw WireFailure.assertion }
                let wage = try MatchJSON.integer(quote["minimum_weekly_wage_minor_units"], min: 1)
                let fee = try MatchJSON.integer(quote["minimum_signing_fee_minor_units"], min: 1)
                let accepted = try await explicitDecision(["decisionAction": "renew", "expected_version": 5, "player_key": player, "weekly_wage_minor_units": wage, "years": 3, "signing_fee_minor_units": fee], version: 6, outcome: "agreed")
                guard let fees = accepted["ledger_entries"] as? [[String: Any]], fees.count == 1 else { throw WireFailure.assertion }
                try check(fees[0]["category"] as? String == "signing-on-fee" && fees[0]["amount_minor_units"] as? Int == -fee, "new public quote produces exactly one actual signing fee")
                let retained = try await explicitDecision(["decisionAction": "retain-trialist", "expected_version": 6, "trialist_key": trialistKey], version: 7, outcome: "retained")
                try check(retained["expired_contract_count"] as? Int == 0 && retained["pending_academy_review_count"] as? Int == 0, "explicit renewal and academy choices clear actual required queues")
                let freshDecision = NativeDecisionController(broker: next, directory: URL(fileURLWithPath: directory))
                let freshStatus = try await freshDecision.perform(decisionRequest(.status), access: matchAccess)
                let freshResult = try await freshDecision.perform(decisionRequest(.resume), access: matchAccess)
                try check(freshStatus.object["phase"] as? String == "confirmed" && (freshResult.object["result"] as? [String: Any])?["resultingVersion"] as? Int == 7, "fresh native Decision owner freely resumes latest acknowledged stage seven")
                guard let latestDecision = try admission.decisionSource(careerID: career) else { throw WireFailure.assertion }
                try check(latestDecision.acknowledged && latestDecision.intent.expectedVersion == 6 && latestDecision.receipt.completed, "durable per-career Decision pointer retains latest exact acknowledgement")
                let office = try await read("")
                try check((office["career"] as? [String: Any])?["version"] as? Int == 7, "saved Office is version seven")
                for suffix in ["/football/club", "/football/squad", "/football/divisions", "/football/fixtures", "/football/calendar", "/economy", "/living-career"] { _ = try await read(suffix) }
                try check(true, "all seven saved Office projections remain readable after explicit choices")
                let finalEconomy = try await read("/economy"), finalLiving = try await read("/living-career")
                let finalContracts = finalEconomy["squad_contracts"] as? [[String: Any]] ?? []
                try check(!finalContracts.contains { ($0["renewal"] as? [String: Any])?["expired"] as? Bool == true } && (finalLiving["youth"] as? [String: Any])?["pending_review_count"] as? Int == 0, "saved public queues remain clear")
                let finalWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
                try check(finalWallet.balance == 499, "all explicit club decisions and free resumes preserve 499 credits")
                if secondFriendly {
                    stage = "native-second-friendly"
                    let cycles = try NativeCareerCycle(directory: URL(fileURLWithPath: directory), scope: admission.scope, careerID: career)
                    guard let firstPointer = try cycles.active(),
                          let firstRetained = try cycles.retainedMatch(operationID: firstPointer.identity.sourceOperationID),
                          let firstFinance = try cycles.retainedWeekly(sourceMatchOperationID: firstPointer.identity.sourceOperationID) else { throw WireFailure.assertion }
                    let currentSquad = try await read("/football/squad")
                    let available = Set((currentSquad["players"] as? [[String: Any]] ?? []).filter { $0["availability"] as? String == "Available" }.compactMap { $0["selection_key"] as? Int })
                    try check(Set(starting + bench).isSubset(of: available), "controlled second XI remains available in the actual public squad")
                    func nextMatchRequest(_ action: CareerMatchAction) throws -> CareerMatchBridgeRequest {
                        var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                        if action == .beginNext { body.merge(selection) { _, value in value }; body["expected_version"] = 7 }
                        return try CareerMatchBridgeRequest(body: body, binding: "wire")
                    }
                    let secondOwner = NativeFirstFriendlyController(broker: next, directory: URL(fileURLWithPath: directory))
                    let secondPlayed = try await secondOwner.perform(nextMatchRequest(.beginNext), access: matchAccess)
                    try check(secondPlayed.object["phase"] as? String == "confirmed", "explicit native second friendly verifies its original receipt")
                    let secondResult = try await secondOwner.perform(nextMatchRequest(.resume), access: matchAccess)
                    guard let second = secondResult.object["result"] as? [String: Any], let secondReport = second["match"] as? [String: Any],
                          let secondFrames = secondReport["frames"] as? [[String: Any]], let secondSource = try admission.journeySource(careerID: career),
                          let secondPointer = try cycles.active() else { throw WireFailure.assertion }
                    try check(second["presentation"] as? String == "full" && second["resultingVersion"] as? Int == 8 && secondReport["fixture_index"] as? Int == -3 && secondReport["competition_round"] as? Int == 2 && !secondFrames.isEmpty, "second native continuation retains actual round two full report and spatial frames")
                    try check(secondReport["away_club"] as? String == report["home_club"] as? String, "second friendly places the actual managed club away")
                    try check(secondPointer.revision == firstPointer.revision + 1 && secondPointer.identity.sourceOperationID != firstPointer.identity.sourceOperationID && secondPointer.identity.resultVersion == 8 && secondSource.phase == .due, "actual second acknowledgement publishes one new active source without overwriting first history")
                    guard let secondAcknowledged = try MatchJournal(root: URL(fileURLWithPath: directory), scope: scope).snapshot() else { throw WireFailure.assertion }
                    try check(secondAcknowledged.acknowledged && secondAcknowledged.intent == secondSource.intent && secondAcknowledged.revision == secondSource.acknowledgementRevision && secondPointer.identity == NativeCareerCycleIdentity(secondSource), "second active pointer binds exact retained receipt, intent and actual durable match acknowledgement")
                    let secondFresh = NativeFirstFriendlyController(broker: next, directory: URL(fileURLWithPath: directory))
                    let secondCompactReply = try await secondFresh.perform(nextMatchRequest(.resume), access: matchAccess)
                    let secondCompact = secondCompactReply.object["result"] as? [String: Any]
                    try check(secondCompact?["presentation"] as? String == "compact" && secondCompact?["resultingVersion"] as? Int == 8 && secondCompact?["match"] == nil, "fresh second match owner returns honest compact history without fabricated replay")
                    guard let secondSummary = secondCompact?["summary"] as? [String: Any], let secondTimeline = secondReport["timeline"] as? [[String: Any]] else { throw WireFailure.assertion }
                    let projectedTimeline = secondTimeline.map { row in row.filter { ["action_id", "minute", "commentary"].contains($0.key) } }
                    try check(secondSummary["fixture_index"] as? Int == -3 && secondSummary["competition_round"] as? Int == 2 && secondSummary["home_goals"] as? Int == secondReport["home_goals"] as? Int && secondSummary["away_goals"] as? Int == secondReport["away_goals"] as? Int, "second compact round and score match the actual full second report")
                    try check(JSONSerialization.data(withJSONObject: secondSummary["timeline"] as Any, options: [.sortedKeys]) == JSONSerialization.data(withJSONObject: projectedTimeline, options: [.sortedKeys]), "second compact action IDs, minutes and commentary match the original full report")
                    let secondWeeklyOwner = NativeWeeklyController(broker: next, directory: URL(fileURLWithPath: directory))
                    func secondWeeklyRequest(_ action: CareerWeeklyAction) throws -> CareerWeeklyBridgeRequest {
                        var body: [String: Any] = ["version": 1, "binding": "wire", "action": action.rawValue, "accountID": account.id, "epoch": identity.epoch, "careerID": career]
                        if action == .begin { body["expected_version"] = 8 }
                        return try CareerWeeklyBridgeRequest(body: body, binding: "wire")
                    }
                    let secondDue = try await secondWeeklyOwner.perform(secondWeeklyRequest(.status), access: matchAccess)
                    try check(secondDue.object["phase"] as? String == "due", "old acknowledged weekly and Decision outcomes cannot mask second weekly due")
                    let secondSettled = try await secondWeeklyOwner.perform(secondWeeklyRequest(.begin), access: matchAccess)
                    try check(secondSettled.object["phase"] as? String == "confirmed", "explicit second native weekly settles and acknowledges once")
                    let secondAccountsReply = try await secondWeeklyOwner.perform(secondWeeklyRequest(.resume), access: matchAccess)
                    guard let secondAccountsResult = secondAccountsReply.object["result"] as? [String: Any], let secondAccounts = secondAccountsResult["accounts"] as? [String: Any],
                          let secondEntries = secondAccounts["entries"] as? [[String: Any]], let secondOpening = secondAccounts["opening_balance_minor_units"] as? Int,
                          let secondClosing = secondAccounts["closing_balance_minor_units"] as? Int else { throw WireFailure.assertion }
                    try check(secondAccountsResult["resultingVersion"] as? Int == 9 && secondAccounts["opening_market_tick"] as? Int == 1 && secondAccounts["closing_market_tick"] as? Int == 2, "second weekly advances saved version eight to nine and tick one to two")
                    try check(secondOpening == accepted["cash_after_minor_units"] as? Int, "second opening cash includes the actual previously acknowledged signing fee")
                    var secondBalance = secondOpening
                    for entry in secondEntries {
                        guard let amount = entry["amount_minor_units"] as? Int, let rowBalance = entry["balance_minor_units"] as? Int else { throw WireFailure.assertion }
                        secondBalance += amount
                        try check(secondBalance == rowBalance, "second actual ledger preserves every row balance")
                    }
                    let secondCategories = secondEntries.compactMap { $0["category"] as? String }
                    try check(secondBalance == secondClosing && ["wages", "gate-and-commercial", "television-income", "operating-costs"].allSatisfy { category in secondCategories.filter { $0 == category }.count == 1 }, "second actual wages, income and costs occur once")
                    try check(try cycles.active() == secondPointer, "settlement preserves immutable active pointer identity")
                    let secondLiving = try await read("/living-career")
                    guard let secondYouth = secondLiving["youth"] as? [String: Any], let secondTrialists = secondYouth["trialists"] as? [[String: Any]],
                          let requiredTrial = secondTrialists.first(where: { $0["review_pending"] as? Bool == true }), let requiredKey = requiredTrial["trialist_key"] as? String else { throw WireFailure.assertion }
                    try check(requiredTrial["trial_matches_remaining"] as? Int == 0, "actual second cycle requires a zero-remaining academy decision")
                    let signed = try await explicitDecision(["decisionAction": "sign-trialist", "expected_version": 9, "trialist_key": requiredKey], version: 10, outcome: "signed")
                    try check(signed["expired_contract_count"] as? Int == 0 && signed["pending_academy_review_count"] as? Int == 0, "explicit native academy signing clears second required queues")
                    let finalOwner = NativeDecisionController(broker: next, directory: URL(fileURLWithPath: directory))
                    let finalResume = try await finalOwner.perform(decisionRequest(.resume), access: matchAccess)
                    try check((finalResume.object["result"] as? [String: Any])?["resultingVersion"] as? Int == 10, "fresh native Decision continuation prioritizes latest acknowledged version ten")
                    let retainedFirst = try cycles.retainedMatch(operationID: firstPointer.identity.sourceOperationID)
                    let retainedFinance = try cycles.retainedWeekly(sourceMatchOperationID: firstPointer.identity.sourceOperationID)
                    try check(retainedFirst?.receipt.rawJSON == firstRetained.receipt.rawJSON && retainedFinance?.receipt.rawJSON == firstFinance.receipt.rawJSON, "second cycle preserves exact original native match and weekly receipts")
                    for suffix in ["/football/club", "/football/squad", "/football/divisions", "/football/fixtures", "/football/calendar", "/economy", "/living-career"] { _ = try await read(suffix) }
                    let lastEconomy = try await read("/economy"), lastLiving = try await read("/living-career")
                    guard let lastContracts = lastEconomy["squad_contracts"] as? [[String: Any]] else { throw WireFailure.assertion }
                    var lastRequiredContract = false
                    for contract in lastContracts {
                        let age = try MatchJSON.integer(contract["age"])
                        guard let owned = contract["is_owned"] as? Bool, let renewal = contract["renewal"] as? [String: Any], let expired = renewal["expired"] as? Bool else { throw WireFailure.assertion }
                        lastRequiredContract = lastRequiredContract || owned && age >= 18 && expired
                    }
                    guard let lastYouth = lastLiving["youth"] as? [String: Any], let lastTrials = lastYouth["trialists"] as? [[String: Any]] else { throw WireFailure.assertion }
                    try check(!lastRequiredContract && !lastTrials.contains { $0["review_pending"] as? Bool == true } && lastYouth["pending_review_count"] as? Int == 0, "all final public projections remain readable and actual required senior/academy queues are clear")
                    let finalSaved = try await read("")
                    let twoCycleWallet = try await next.readNativeAppleWallet(accountID: account.id, expectedEpoch: identity.epoch)
                    try check((finalSaved["career"] as? [String: Any])?["version"] as? Int == 10 && twoCycleWallet.balance == 499, "native two-cycle journey finishes version ten with499 credits")
                }

            }
            _ = try await next.perform(.logout)
            try check(store.saved == nil, "confirmed logout clears mock credential")
            await broker.close(); await next.close()
            let evidence: [String: Any] = ["result": "PASS", "checks": checks, "check_count": checks.count,
                "transport": "Actual native Security signer, session driver/coordinator, Foundation HTTP, shared load/match/weekly admission, native owners and durable journals against isolated Laravel",
                "limits": ["Memory-only secure store; no actual Keychain", "Synthetic signed Apple provider and credential-state callback", "Fresh controllers in one process; no process-kill/fault proof", "No WebKit/SwiftUI/Office rendering, watched replay, simulator UI or physical device", "Controlled FIX-J02 when explicitly selected; no complete connected-career acceptance"]]
            print(String(decoding: try JSONSerialization.data(withJSONObject: evidence, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self))
        } catch {
            // Never interpolate arbitrary errors, credentials or response bodies.
            print("{\"result\":\"FAIL\",\"stage\":\"\(stage)\",\"code\":\"controlled_wire_failed\"}")
            exit(1)
        }
    }
}
