import Foundation
import Darwin

@main struct DecisionTests {
    static var checks = 0
    static let source = "87654321-abcd-0000-0000-123456789Abc"
    static let weekly = "12345678-abcd-0000-0000-123456789aBc"
    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        checks += 1; guard try condition() else { fatalError(message) }
    }
    static func rejects(_ message: String, _ action: () throws -> Void) {
        checks += 1; do { try action() } catch { return }; fatalError("accepted: " + message)
    }
    static func json(_ value: Any) throws -> Data { try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes]) }
    static func makeIntent(_ input: [String: Any], account: Int = 1, career: Int = 2, source: String = source) throws -> DecisionIntent {
        let scope = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: account)
        return try DecisionIntent(scope: scope, careerID: career, sourceMatchOperationID: source, input: input)
    }
    // Synthetic wire examples; these do not predict or execute server decisions.
    static func effect(_ i: DecisionIntent, status: String = "agreed", attempts: Int = 2) -> [String: Any] {
        let null = NSNull()
        var e: [String: Any] = ["source_match_operation_id": i.sourceMatchOperationID, "weekly_operation_id": i.weeklyOperationID, "action": i.action.rawValue, "cash_before_minor_units": 1000, "cash_after_minor_units": 1000, "ledger_entries": [], "expired_contract_count": 1, "pending_academy_review_count": 1, "player_key": null, "player_present": null, "contract": null, "contract_outcome": null, "trialist_key": null, "trialist_present": null, "trialist": null, "new_player_key": null, "academy_outcome": null]
        if i.action.contractAction {
            let agreed = i.action == .renew && status == "agreed"
            let actual = i.action == .releaseExpiredPlayer ? "released" : status
            let present = actual == "agreed" || actual == "rejected"
            e["player_key"] = i.playerKey!; e["player_present"] = present
            if present {
                e["contract"] = ["weekly_wage_minor_units": agreed ? i.terms!.weeklyWageMinorUnits : 50, "expires_tick": agreed ? 12345 : 0, "renewal_status": agreed ? "agreed" : "rejected", "renewal_attempts": agreed ? 0 : attempts, "youth_contract": false]
            }
            e["contract_outcome"] = ["status": actual, "attempts": attempts, "attempts_remaining": actual == "rejected" ? 3 - attempts : 0, "minimum_weekly_wage_minor_units": 100, "minimum_signing_fee_minor_units": 10, "agreed_weekly_wage_minor_units": agreed ? i.terms!.weeklyWageMinorUnits as Any : null, "agreed_contract_years": agreed ? i.terms!.years as Any : null, "agreed_contract_games": agreed ? (i.terms!.years * 52) as Any : null, "message": "Saved actual outcome", "player_name": "Player Ω"]
            if agreed, i.terms!.signingFeeMinorUnits > 0 {
                let fee = i.terms!.signingFeeMinorUnits
                e["cash_after_minor_units"] = 1000 - fee
                e["ledger_entries"] = [["tick": 5, "category": "signing-on-fee", "amount_minor_units": -fee, "balance_minor_units": 1000 - fee, "description": "Renewal signing-on fee for Player Ω"]]
            }
        } else {
            e["trialist_key"] = i.trialistKey!; e["trialist_present"] = i.action == .retainTrialist
            switch i.action {
            case .signTrialist: e["academy_outcome"] = "signed"; e["new_player_key"] = 100
            case .retainTrialist: e["academy_outcome"] = "retained"; e["trialist"] = ["trial_matches_remaining": 2, "trial_matches_completed": 1, "review_pending": false]
            default: e["academy_outcome"] = "released"
            }
        }
        return e
    }
    static func receipt(_ i: DecisionIntent, _ effect: [String: Any]) -> [String: Any] {
        ["schema_version": 1, "family": "career-club-decision", "account_id": i.scope.accountID, "career_id": i.careerID, "operation_id": i.operationID, "intent_sha256": i.digest, "expected_version": i.expectedVersion, "result_version": i.expectedVersion + 1, "status": "completed", "effect": effect, "completed_at": "2026-12-08T12:00:00.000001Z"]
    }
    static func main() throws {
        if CommandLine.arguments[1] == "--child" {
            let root = URL(fileURLWithPath: CommandLine.arguments[2])
            let intent = try makeIntent(MatchJSON.parse(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3]))))
            let journal: DecisionJournal
            do { journal = try DecisionJournal(root: root, scope: intent.scope) } catch JournalFailure.busy { exit(2) }
            if CommandLine.arguments[4] == "restore" {
                guard let s = try journal.snapshot(), !s.acknowledged, s.intent == intent else { exit(3) }; print("restored unknown " + intent.digest)
            } else {
                do { try journal.begin(intent); print("created") } catch DecisionCoreFailure.pending { exit(2) } catch JournalFailure.busy { exit(2) }
            }
            return
        }
        let fixture = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("club-decision-intent-vectors.json")
        let vectors = try MatchJSON.parse(Data(contentsOf: fixture))["vectors"] as! [[String: Any]]
        var intents: [ClubDecisionAction: DecisionIntent] = [:]
        for v in vectors {
            let i = try makeIntent(v["input"] as! [String: Any], account: v["account_id"] as! Int, career: v["career_id"] as! Int, source: v["match_operation_id"] as! String)
            try check(i.preimage == v["preimage"] as! String, "eleven-position exact preimage")
            try check(i.digest == v["intent_sha256"] as! String, "exact decision digest")
            try check(try DecisionIntent(scope: i.scope, careerID: i.careerID, sourceMatchOperationID: i.sourceMatchOperationID, inputJSON: i.submissionJSON) == i, "strict submission round trip")
            try check(try DecisionReceipt(data: json(receipt(i, effect(i))), matching: i).completed, "valid five-action receipt \(i.action)")
            intents[i.action] = i
        }
        let base = intents[.renew]!, input = try MatchJSON.parse(base.submissionJSON)
        for value: Any in [true, 1.0, "4", 0, -1, MatchJSON.max, UInt64.max, NSNull()] {
            var invalid = input; invalid["expected_version"] = value
            rejects("strict version") { _ = try makeIntent(invalid) }
        }
        for field in input.keys {
            var invalid = input; invalid.removeValue(forKey: field)
            rejects("required action input field") { _ = try makeIntent(invalid) }
        }
        for (key, value): (String, Any) in [("player_key", -1), ("weekly_wage_minor_units", 0), ("years", 0), ("years", 6), ("signing_fee_minor_units", -1), ("action", "auto-accept"), ("trialist_key", "extra"), ("source_match_operation_id", source), ("weekly_operation_id", weekly + "\n")] {
            var invalid = input; invalid[key] = value
            rejects("invalid typed command \(key)") { _ = try makeIntent(invalid) }
        }
        for i in intents.values {
            var invalid = try MatchJSON.parse(i.submissionJSON)
            invalid[i.action.contractAction ? "trialist_key" : "player_key"] = i.action.contractAction ? "other" : 0
            rejects("cross-action target fields denied") { _ = try makeIntent(invalid) }
            if i.action != .renew { invalid = try MatchJSON.parse(i.submissionJSON); invalid["years"] = 3; rejects("offer terms denied on other actions") { _ = try makeIntent(invalid) } }
        }
        for key in ["", "bad/key", String(repeating: "x", count: 51), "trial\n", "é"] {
            var invalid = try MatchJSON.parse(intents[.retainTrialist]!.submissionJSON); invalid["trialist_key"] = key
            rejects("strict trialist token") { _ = try makeIntent(invalid) }
        }
        var casing = input; casing["operation_id"] = "ABCDEF01-0000-0000-0000-ABCDEF012345"
        let exactCase = try makeIntent(casing)
        casing["operation_id"] = "abcdef01-0000-0000-0000-abcdef012345"
        try check(try makeIntent(casing).digest != exactCase.digest, "exact UUID case remains identity with no version restriction")
        let duplicate = String(data: base.submissionJSON, encoding: .utf8)!.replacingOccurrences(of: "\"years\":3", with: "\"ye\\u0061rs\":3,\"years\":3")
        rejects("decoded duplicate command key") { _ = try DecisionIntent(scope: base.scope, careerID: 2, sourceMatchOperationID: source, inputJSON: Data(duplicate.utf8)) }
        var feeInput = input; feeInput["signing_fee_minor_units"] = 25
        let feeIntent = try makeIntent(feeInput), feeEffect = effect(feeIntent), feeReceipt = receipt(feeIntent, feeEffect)
        let complete = try json(feeReceipt)
        try check(try DecisionReceipt(data: complete, matching: feeIntent).effect!.cashAfterMinorUnits == 975, "explicit accepted fee once")
        let rejected = try DecisionEffect(object: effect(feeIntent, status: "rejected", attempts: 1), matching: feeIntent)
        try check(rejected.contractOutcome!.status == "rejected" && rejected.ledgerEntries.isEmpty && rejected.playerPresent == true, "rejected offer is completed saved outcome without fee")
        let failed = try DecisionEffect(object: effect(feeIntent, status: "failed", attempts: 3), matching: feeIntent)
        try check(failed.playerPresent == false && failed.contract == nil && failed.contractOutcome!.attemptsRemaining == 0, "third failed talks release without fee")
        let release = try DecisionEffect(object: effect(intents[.releaseExpiredPlayer]!, attempts: 2), matching: intents[.releaseExpiredPlayer]!)
        try check(release.contractOutcome!.attempts == 2, "explicit release preserves actual prior attempts")
        try receiptTests(feeIntent, effect: feeEffect, receipt: feeReceipt, intents: intents)
        var absent = feeReceipt
        for field in ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"] { absent[field] = NSNull() }
        absent["status"] = "not_observed"
        let absentData = try json(absent)
        try check(try !DecisionReceipt(data: absentData, matching: feeIntent).completed, "not observed remains nonterminal")
        absent["intent_sha256"] = feeIntent.digest
        rejects("nonterminal requires null evidence") { _ = try DecisionReceipt(data: json(absent), matching: feeIntent) }
        try journalTests(base: feeIntent, complete: complete, absent: absentData)
        print("PASS \(checks) checks, \(vectors.count) decision intent goldens; pure decision018 only")
    }
    static func receiptTests(_ i: DecisionIntent, effect e: [String: Any], receipt r: [String: Any], intents: [ClubDecisionAction: DecisionIntent]) throws {
        for field in r.keys {
            var invalid = r; invalid.removeValue(forKey: field)
            rejects("missing receipt key") { _ = try DecisionReceipt(data: json(invalid), matching: i) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("schema_version", true), ("family", "career-weekly-accounts"), ("account_id", 2), ("career_id", 3), ("operation_id", "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF"), ("expected_version", 5), ("result_version", 99), ("intent_sha256", String(repeating: "0", count: 64)), ("status", "rejected"), ("completed_at", "2026-02-30T12:00:00.000001Z"), ("completed_at", "2026-12-08T12:00:00.001Z"), ("completed_at", "2026-12-08T24:00:00.000001Z")] {
            var invalid = r; invalid[key] = value
            rejects("receipt binding and clock") { _ = try DecisionReceipt(data: json(invalid), matching: i) }
        }
        for field in e.keys {
            var invalid = e; invalid.removeValue(forKey: field)
            rejects("all seventeen effect fields required") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for (key, value): (String, Any) in [("source_match_operation_id", source.lowercased()), ("weekly_operation_id", weekly.lowercased()), ("action", "release-expired-player"), ("player_key", 7), ("player_present", 1), ("cash_after_minor_units", 974), ("cash_before_minor_units", "1000"), ("expired_contract_count", -1), ("pending_academy_review_count", true), ("trialist_key", "mixed-branch"), ("contract", NSNull()), ("ledger_entries", [])] {
            var invalid = e; invalid[key] = value
            rejects("effect source branch cash type") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        let contract = e["contract"] as! [String: Any], outcome = e["contract_outcome"] as! [String: Any], row = (e["ledger_entries"] as! [[String: Any]])[0]
        for field in contract.keys {
            var c = contract; c.removeValue(forKey: field); var invalid = e; invalid["contract"] = c
            rejects("contract exact keys") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("weekly_wage_minor_units", 100001), ("expires_tick", -1), ("renewal_status", "rejected"), ("renewal_attempts", 1), ("youth_contract", 0)] {
            var c = contract; c[key] = value; var invalid = e; invalid["contract"] = c
            rejects("contract typed accepted terms") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for field in outcome.keys {
            var o = outcome; o.removeValue(forKey: field); var invalid = e; invalid["contract_outcome"] = o
            rejects("contract outcome ten keys") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("status", "released"), ("attempts", 0), ("attempts", 4), ("attempts_remaining", 1), ("agreed_weekly_wage_minor_units", 1), ("agreed_contract_years", 1), ("agreed_contract_games", 52), ("minimum_signing_fee_minor_units", -1), ("message", ""), ("message", String(repeating: "é", count: 1025)), ("player_name", String(repeating: "é", count: 129))] {
            var o = outcome; o[key] = value; var invalid = e; invalid["contract_outcome"] = o
            rejects("contract outcome status attempts terms text") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for field in row.keys {
            var ledgerRow = row; ledgerRow.removeValue(forKey: field); var invalid = e; invalid["ledger_entries"] = [ledgerRow]
            rejects("fee ledger exact keys") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("tick", -1), ("category", "wages"), ("amount_minor_units", -24), ("balance_minor_units", 974), ("description", ""), ("description", String(repeating: "é", count: 1025))] {
            var ledgerRow = row; ledgerRow[key] = value; var invalid = e; invalid["ledger_entries"] = [ledgerRow]
            rejects("fee ledger exact signed chain") { _ = try DecisionEffect(object: invalid, matching: i) }
        }
        var twice = e; twice["ledger_entries"] = [row, row]
        rejects("no second fee entry") { _ = try DecisionEffect(object: twice, matching: i) }
        var overflow = e; overflow["cash_before_minor_units"] = -MatchJSON.max; overflow["cash_after_minor_units"] = -MatchJSON.max
        rejects("unsafe signing fee subtraction") { _ = try DecisionEffect(object: overflow, matching: i) }
        var rejected = effect(i, status: "rejected", attempts: 1)
        var rejectedOutcome = rejected["contract_outcome"] as! [String: Any]
        rejectedOutcome["agreed_contract_years"] = 3; rejected["contract_outcome"] = rejectedOutcome
        rejects("rejected cannot carry accepted terms") { _ = try DecisionEffect(object: rejected, matching: i) }
        rejected = effect(i, status: "rejected", attempts: 3)
        rejects("third rejection must be final failed") { _ = try DecisionEffect(object: rejected, matching: i) }
        var failed = effect(i, status: "failed", attempts: 2)
        rejects("failure only actual third attempt") { _ = try DecisionEffect(object: failed, matching: i) }
        failed = effect(i, status: "failed", attempts: 3); failed["player_present"] = true
        rejects("final failed player must be released") { _ = try DecisionEffect(object: failed, matching: i) }
        var zeroFee = effect(intents[.renew]!)
        zeroFee["cash_before_minor_units"] = -25; zeroFee["cash_after_minor_units"] = -25
        try check(try DecisionEffect(object: zeroFee, matching: intents[.renew]!).cashAfterMinorUnits == -25, "signed cash no-fee unchanged")
        zeroFee["ledger_entries"] = [row]
        rejects("no-fee decision cannot add ledger") { _ = try DecisionEffect(object: zeroFee, matching: intents[.renew]!) }
        for action in [ClubDecisionAction.signTrialist, .retainTrialist, .releaseTrialist] {
            let intent = intents[action]!, valid = effect(intents[action]!)
            for key in ["player_key", "player_present", "contract", "contract_outcome"] {
                var invalid = valid; invalid[key] = 0
                rejects("academy inactive contract explicit null") { _ = try DecisionEffect(object: invalid, matching: intent) }
            }
            var invalid = valid; invalid["trialist_key"] = "wrong-target"
            rejects("academy target exact") { _ = try DecisionEffect(object: invalid, matching: intent) }
            invalid = valid; invalid["academy_outcome"] = action == .signTrialist ? "released" : "signed"
            rejects("academy outcome action agrees") { _ = try DecisionEffect(object: invalid, matching: intent) }
            invalid = valid; invalid["new_player_key"] = action == .signTrialist ? NSNull() : 200
            rejects("academy registration only signed") { _ = try DecisionEffect(object: invalid, matching: intent) }
            invalid = valid; invalid["cash_after_minor_units"] = 999
            rejects("academy action cannot change cash") { _ = try DecisionEffect(object: invalid, matching: intent) }
        }
        let retained = effect(intents[.retainTrialist]!), trial = retained["trialist"] as! [String: Any]
        for field in trial.keys {
            var t = trial; t.removeValue(forKey: field); var invalid = retained; invalid["trialist"] = t
            rejects("retained trial exact fields") { _ = try DecisionEffect(object: invalid, matching: intents[.retainTrialist]!) }
        }
        for (key, value): (String, Any) in [("trial_matches_remaining", 0), ("trial_matches_completed", -1), ("review_pending", true), ("review_pending", 0)] {
            var t = trial; t[key] = value; var invalid = retained; invalid["trialist"] = t
            rejects("retained trial wire constraints") { _ = try DecisionEffect(object: invalid, matching: intents[.retainTrialist]!) }
        }
        let raw = String(data: try json(r), encoding: .utf8)!
        for duplicate in ["\"status\":\"completed\",", "\"stat\\u0075s\":\"completed\","] {
            rejects("duplicate receipt alias") { _ = try DecisionReceipt(data: Data(("{" + duplicate + raw.dropFirst()).utf8), matching: i) }
        }
        let nested = raw.replacingOccurrences(of: "\"attempts\":2", with: "\"attempts\":2,\"attempts\":2")
        rejects("nested duplicate outcome key") { _ = try DecisionReceipt(data: Data(nested.utf8), matching: i) }
        var maximum = try MatchJSON.parse(i.submissionJSON); maximum["expected_version"] = MatchJSON.max - 1
        let maxIntent = try makeIntent(maximum)
        try check(try DecisionReceipt(data: json(receipt(maxIntent, effect(maxIntent))), matching: maxIntent).completed, "maximum safe result generation")
    }
    static func journalTests(base: DecisionIntent, complete: Data, absent: Data) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = try DecisionJournal(root: root, scope: base.scope)
        try check(try journal.snapshot() == nil, "empty snapshot")
        try journal.begin(base)
        let originalSnapshot = try journal.snapshot()!
        try check(originalSnapshot.intent == base && !originalSnapshot.acknowledged, "immutable pending snapshot")
        rejects("second decision pending") { try journal.begin(base) }
        let inputFile = root.appendingPathComponent("synthetic-input.json")
        try base.submissionJSON.write(to: inputFile)
        func child(_ mode: String, _ at: URL) throws -> Process {
            let p = Process(); p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); p.arguments = ["--child", at.path, inputFile.path, mode]
            p.standardOutput = Pipe(); p.standardError = Pipe(); try p.run(); return p
        }
        let restoredProcess = try child("restore", root); restoredProcess.waitUntilExit()
        try check(restoredProcess.terminationStatus == 0, "subprocess restore retains original intent unknown")
        let competingRoot = root.appendingPathComponent("competing")
        _ = try DecisionJournal(root: competingRoot, scope: base.scope)
        let p1 = try child("begin", competingRoot), p2 = try child("begin", competingRoot)
        p1.waitUntilExit(); p2.waitUntilExit()
        try check([p1.terminationStatus, p2.terminationStatus].sorted() == [0, 2], "two processes one decision pending")
        let first = try journal.observe(complete)
        let restored = try DecisionJournal(root: root, scope: base.scope)
        try check(try restored.pendingIntent() == base, "restore exact identity")
        rejects("restore loses transient receipt authority") { try restored.acknowledge(first) }
        _ = try restored.observe(absent)
        rejects("cross-instance absence invalidates") { try journal.acknowledge(first) }
        let beforeFailure = try journal.observe(complete)
        rejects("cross-instance failed lookup") { _ = try restored.observe(nil) }
        rejects("cross-instance failure invalidates") { try journal.acknowledge(beforeFailure) }
        for late in [nil, complete] as [Data?] {
            let old = try journal.beginObservation(), new = try journal.beginObservation()
            let current = try journal.observe(new, receiptData: complete)
            rejects("stale callback rejected") { _ = try journal.observe(old, receiptData: late) }
            try journal.acknowledge(current)
            try check(try journal.snapshot()!.acknowledged, "stale old callback preserves newer acknowledgement")
            try journal.begin(base)
        }
        let lookup = try journal.beginObservation()
        let current = try journal.observe(lookup, receiptData: complete)
        rejects("current failure") { _ = try journal.observe(lookup, receiptData: nil) }
        rejects("current failure invalidates candidate") { try journal.acknowledge(current) }
        let olderLookup = try journal.beginObservation()
        let latestLookup = try restored.beginObservation()
        rejects("out of order earlier positive") { _ = try journal.observe(olderLookup, receiptData: complete) }
        let final = try restored.observe(latestLookup, receiptData: complete)
        let beforeAuth = try restored.snapshot()
        var authorizations = 0
        rejects("authorization before write can deny") {
            try restored.acknowledge(final) { authorizations += 1; throw DecisionCoreFailure.staleObservation }
        }
        let afterDeniedAuth = try restored.snapshot()
        try check(authorizations == 1 && afterDeniedAuth == beforeAuth, "denied authorization leaves original pending record")
        try restored.acknowledge(final) { authorizations += 1 }
        let afterAllowedAuth = try restored.snapshot()!
        try check(authorizations == 2 && afterAllowedAuth.acknowledged, "authorized explicit acknowledgement")
        rejects("stale ack never authorizes") { try restored.acknowledge(final) { authorizations += 1 } }
        try check(authorizations == 2, "stale authorizer never called")
        try check(try journal.pendingIntent() == nil, "ack persisted")
        let acknowledged = try DecisionJournal(root: root, scope: base.scope).snapshot()!
        try check(acknowledged.acknowledged && acknowledged.intent == base, "acknowledged restart differs from empty")
        try check(acknowledged.revision > originalSnapshot.revision && !originalSnapshot.acknowledged, "prior snapshot remains immutable")
        let other = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: 2)
        try check(try DecisionJournal(root: root, scope: other).snapshot() == nil, "account scoping")
        let anotherOrigin = try JournalScope(applicationBase: URL(string: "https://other.test/api/v1/")!, accountID: 1)
        try check(try DecisionJournal(root: root, scope: anotherOrigin).snapshot() == nil, "origin scoping")
        rejects("cannot begin other account intent") { try DecisionJournal(root: root, scope: other).begin(base) }
        try journal.begin(base)
        let record = root.appendingPathComponent("decision-v1-" + base.scope.storageKey + ".json")
        try check((try FileManager.default.attributesOfItem(atPath: record.path)[.posixPermissions] as! NSNumber).intValue == 0o600, "private record permissions")
        try check((try FileManager.default.attributesOfItem(atPath: root.path)[.posixPermissions] as! NSNumber).intValue == 0o700, "private directory permissions")
        try check(try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".tmp") }.isEmpty, "atomic replace leaves no temporary record")
        let originalBytes = try Data(contentsOf: record)
        var envelope = try MatchJSON.parse(originalBytes)
        envelope["checksum"] = String(repeating: "0", count: 64)
        try json(envelope).write(to: record)
        rejects("checksum corruption fails closed") { _ = try journal.snapshot() }
        rejects("cannot replace corrupt pending") { try journal.begin(base) }
        try originalBytes.write(to: record)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: record.path)
        rejects("insecure permissions fail closed") { _ = try journal.snapshot() }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: record.path)
        try FileManager.default.removeItem(at: record)
        try FileManager.default.createSymbolicLink(at: record, withDestinationURL: inputFile)
        rejects("symlink record fails closed") { _ = try journal.snapshot() }
    }
}
