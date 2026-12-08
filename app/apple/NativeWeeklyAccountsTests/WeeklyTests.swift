import Foundation
import Darwin

@main struct WeeklyTests {
    static var checks = 0
    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        checks += 1; guard try condition() else { fatalError(message) }
    }
    static func rejects(_ message: String, _ action: () throws -> Void) {
        checks += 1; do { try action() } catch { return }; fatalError("accepted: " + message)
    }
    static func json(_ value: Any) throws -> Data { try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes]) }
    static let source = "87654321-abcd-0000-0000-123456789Abc"
    static func makeIntent(_ command: [String: Any], account: Int = 1, career: Int = 2, match: String = source) throws -> WeeklyIntent {
        let scope = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: account)
        return try WeeklyIntent(scope: scope, careerID: career, sourceMatchOperationID: match, input: command)
    }
    static func main() throws {
        if CommandLine.arguments[1] == "--child" {
            let root = URL(fileURLWithPath: CommandLine.arguments[2])
            let intent = try makeIntent(MatchJSON.parse(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3]))))
            let journal: WeeklyJournal
            do { journal = try WeeklyJournal(root: root, scope: intent.scope) } catch JournalFailure.busy { exit(2) }
            if CommandLine.arguments[4] == "restore" {
                guard let s = try journal.snapshot(), !s.acknowledged, s.intent == intent else { exit(3) }; print("restored unknown " + intent.digest)
            } else {
                do { try journal.begin(intent); print("created") } catch WeeklyCoreFailure.pending { exit(2) } catch JournalFailure.busy { exit(2) }
            }
            return
        }
        let fixture = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("weekly-accounts-intent-vectors.json")
        let vectors = try MatchJSON.parse(Data(contentsOf: fixture))["vectors"] as! [[String: Any]]
        var base: WeeklyIntent!
        for v in vectors {
            let i = try makeIntent(v["command"] as! [String: Any], account: v["account_id"] as! Int, career: v["career_id"] as! Int, match: v["match_operation_id"] as! String)
            try check(i.preimage == v["preimage"] as! String, "exact canonical preimage")
            try check(i.digest == v["intent_sha256"] as! String, "exact canonical digest")
            try check(try WeeklyIntent(scope: i.scope, careerID: i.careerID, sourceMatchOperationID: i.sourceMatchOperationID, inputJSON: i.submissionJSON) == i, "submission round trip")
            if base == nil { base = i }
        }
        let command = try MatchJSON.parse(base.submissionJSON)
        for value: Any in [true, 1.0, 1.5, "2", NSNull(), 0, -1, MatchJSON.max, UInt64.max] {
            var invalid = command; invalid["expected_version"] = value
            rejects("strict version") { _ = try makeIntent(invalid) }
        }
        for field in command.keys {
            var invalid = command; invalid.removeValue(forKey: field)
            rejects("missing command field") { _ = try makeIntent(invalid) }
        }
        var extra = command; extra["source_match_operation_id"] = source
        rejects("source not accepted from body") { _ = try makeIntent(extra) }
        for uuid in [source + "\n", source + " ", "not-a-uuid", ""] {
            rejects("strict source uuid") { _ = try makeIntent(command, match: uuid) }
            var invalid = command; invalid["operation_id"] = uuid
            rejects("strict operation uuid") { _ = try makeIntent(invalid) }
        }
        let duplicateCommand = Data("{\"operation_id\":\"\(base.operationID)\",\"expected_version\":2,\"expected\\u005fversion\":2}".utf8)
        rejects("duplicate decoded command keys") { _ = try WeeklyIntent(scope: base.scope, careerID: base.careerID, sourceMatchOperationID: source, inputJSON: duplicateCommand) }

        // Synthetic protocol-format example with signed cash, real chain semantics and no generated finance.
        let entries: [[String: Any]] = [
            ["tick": 5, "category": "wages", "amount_minor_units": -200, "balance_minor_units": -100, "description": "Weekly wages"],
            ["tick": 5, "category": "gate", "amount_minor_units": 150, "balance_minor_units": 50, "description": "Friendly gate receipts"]
        ]
        let transfer: [String: Any] = ["player_name": "Player Ω", "position": "GK", "from_club": "Fixture FC", "to_club": "Other FC"]
        let effect: [String: Any] = ["source_match_operation_id": source, "opening_market_tick": 4, "closing_market_tick": 5, "opening_balance_minor_units": 100, "closing_balance_minor_units": 50, "entries": entries, "transfer_budget_minor_units": 1000, "wage_budget_minor_units": 250, "weekly_payroll_minor_units": 200, "wage_variance_minor_units": 50, "chairman_warning": NSNull(), "computer_transfers": [transfer]]
        let receipt: [String: Any] = ["schema_version": 1, "family": "career-weekly-accounts", "account_id": 1, "career_id": 2, "operation_id": base.operationID, "intent_sha256": base.digest, "expected_version": 2, "result_version": 3, "status": "completed", "effect": effect, "completed_at": "2026-12-08T12:00:00.000001Z"]
        let complete = try json(receipt)
        let decoded = try WeeklyReceipt(data: complete, matching: base)
        try check(decoded.completed && decoded.effect!.closingBalanceMinorUnits == 50 && decoded.effect!.entries[0].amountMinorUnits == -200, "completed signed ledger effect")
        for field in receipt.keys {
            var invalid = receipt; invalid.removeValue(forKey: field)
            rejects("missing receipt field") { _ = try WeeklyReceipt(data: json(invalid), matching: base) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("schema_version", true), ("family", "career-match"), ("account_id", 3), ("career_id", 3), ("operation_id", base.operationID.lowercased()), ("expected_version", 3), ("result_version", 4), ("intent_sha256", String(repeating: "0", count: 64)), ("status", "unknown"), ("completed_at", "2026-02-30T12:00:00.000001Z"), ("completed_at", "2026-12-08T24:00:00.000001Z"), ("completed_at", "2026-12-08T12:00:00.001Z"), ("completed_at", "2026-12-08T12:00:00.000001+00:00")] {
            var invalid = receipt; invalid[key] = value
            rejects("invalid receipt \(key)") { _ = try WeeklyReceipt(data: json(invalid), matching: base) }
        }
        for field in effect.keys {
            var invalid = effect; invalid.removeValue(forKey: field)
            rejects("missing effect field") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        for (key, value): (String, Any) in [("extra", 0), ("source_match_operation_id", source.lowercased()), ("opening_market_tick", -1), ("closing_market_tick", 6), ("opening_balance_minor_units", 99), ("closing_balance_minor_units", 51), ("transfer_budget_minor_units", -1), ("wage_budget_minor_units", -1), ("weekly_payroll_minor_units", -1), ("wage_variance_minor_units", 51), ("chairman_warning", ""), ("chairman_warning", String(repeating: "é", count: 1025)), ("entries", []), ("entries", Array(repeating: entries[0], count: 261)), ("computer_transfers", Array(repeating: transfer, count: 1001))] {
            var invalid = effect; invalid[key] = value
            rejects("invalid effect \(key)") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        for field in entries[0].keys {
            var row = entries[0]; row.removeValue(forKey: field); var invalid = effect; invalid["entries"] = [row, entries[1]]
            rejects("missing ledger row field") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        for (key, value): (String, Any) in [("extra", 0), ("tick", 4), ("amount_minor_units", -201), ("balance_minor_units", -101), ("amount_minor_units", true), ("category", ""), ("category", String(repeating: "é", count: 51)), ("description", String(repeating: "é", count: 1025))] {
            var row = entries[0]; row[key] = value; var invalid = effect; invalid["entries"] = [row, entries[1]]
            rejects("invalid ledger row") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        for field in transfer.keys {
            var row = transfer; row.removeValue(forKey: field); var invalid = effect; invalid["computer_transfers"] = [row]
            rejects("missing transfer field") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        for value: Any in ["", String(repeating: "é", count: 129), NSNull(), 7] {
            var row = transfer; row["player_name"] = value; var invalid = effect; invalid["computer_transfers"] = [row]
            rejects("invalid transfer text bytes/type") { _ = try WeeklyEffect(object: invalid, matching: base) }
        }
        var overflow = effect
        overflow["opening_balance_minor_units"] = MatchJSON.max
        overflow["entries"] = [["tick": 5, "category": "gate", "amount_minor_units": 1, "balance_minor_units": MatchJSON.max, "description": "Invalid intermediate sum"]]
        overflow["closing_balance_minor_units"] = MatchJSON.max
        rejects("unsafe intermediate ledger balance") { _ = try WeeklyEffect(object: overflow, matching: base) }
        var negative = effect; negative["wage_budget_minor_units"] = 0; negative["wage_variance_minor_units"] = -200
        try check(try WeeklyEffect(object: negative, matching: base).wageVarianceMinorUnits == -200, "signed wage variance")
        var boundaries = effect
        boundaries["opening_market_tick"] = MatchJSON.max - 1; boundaries["closing_market_tick"] = MatchJSON.max
        boundaries["opening_balance_minor_units"] = -MatchJSON.max; boundaries["closing_balance_minor_units"] = MatchJSON.max
        boundaries["entries"] = [["tick": MatchJSON.max, "category": "gate", "amount_minor_units": MatchJSON.max, "balance_minor_units": 0, "description": "Safe signed boundary"], ["tick": MatchJSON.max, "category": "television", "amount_minor_units": MatchJSON.max, "balance_minor_units": MatchJSON.max, "description": "Safe signed boundary"]]
        try check(try WeeklyEffect(object: boundaries, matching: base).closingBalanceMinorUnits == MatchJSON.max, "signed safe maximum chain")
        let raw = String(data: complete, encoding: .utf8)!
        for key in ["status", "stat\\u0075s"] {
            rejects("duplicate receipt decoded key") { _ = try WeeklyReceipt(data: Data(("{\"\(key)\":\"completed\"," + raw.dropFirst()).utf8), matching: base) }
        }
        let nestedDuplicate = raw.replacingOccurrences(of: "\"category\":\"wages\"", with: "\"category\":\"bad\",\"category\":\"wages\"")
        rejects("duplicate nested ledger key") { _ = try WeeklyReceipt(data: Data(nestedDuplicate.utf8), matching: base) }
        var absentObject = receipt
        for field in ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"] { absentObject[field] = NSNull() }
        absentObject["status"] = "not_observed"
        let absent = try json(absentObject)
        try check(try !WeeklyReceipt(data: absent, matching: base).completed, "nonterminal evidence all null")
        absentObject["intent_sha256"] = base.digest
        rejects("nonterminal evidence must be null") { _ = try WeeklyReceipt(data: json(absentObject), matching: base) }
        var maxReceipt = receipt
        let maximumIntent = try makeIntent(["operation_id": base.operationID, "expected_version": MatchJSON.max - 1])
        maxReceipt["expected_version"] = MatchJSON.max - 1; maxReceipt["result_version"] = MatchJSON.max; maxReceipt["intent_sha256"] = maximumIntent.digest
        try check(try WeeklyReceipt(data: json(maxReceipt), matching: maximumIntent).completed, "maximum result version")
        var bounded = effect
        let longTransfer = Dictionary(uniqueKeysWithValues: transfer.keys.map { ($0, String(repeating: "x", count: 256)) })
        bounded["computer_transfers"] = Array(repeating: longTransfer, count: 1000)
        bounded["chairman_warning"] = String(repeating: "x", count: 2048)
        let zeroRow: [String: Any] = ["tick": 5, "category": String(repeating: "x", count: 100), "amount_minor_units": 0, "balance_minor_units": 100, "description": String(repeating: "x", count: 2048)]
        bounded["entries"] = Array(repeating: zeroRow, count: 260); bounded["closing_balance_minor_units"] = 100
        var boundedReceipt = receipt; boundedReceipt["effect"] = bounded
        let boundedData = try json(boundedReceipt)
        try check(boundedData.count > 65536, "valid weekly effect exceeds old match receipt cap")
        try check(try WeeklyReceipt(data: boundedData, matching: base).effect!.computerTransfers.count == 1000, "maximum bounded ledger and transfers")
        try journalTests(base: base, complete: complete, absent: absent)
        print("PASS \(checks) checks, \(vectors.count) weekly intent goldens; pure weekly018 only")
    }
    static func journalTests(base: WeeklyIntent, complete: Data, absent: Data) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = try WeeklyJournal(root: root, scope: base.scope)
        try check(try journal.snapshot() == nil, "empty snapshot")
        try journal.begin(base)
        let originalSnapshot = try journal.snapshot()!
        try check(originalSnapshot.intent == base && !originalSnapshot.acknowledged, "immutable pending snapshot")
        rejects("second weekly pending") { try journal.begin(base) }
        let inputFile = root.appendingPathComponent("synthetic-input.json")
        try base.submissionJSON.write(to: inputFile)
        func child(_ mode: String, _ at: URL) throws -> Process {
            let p = Process(); p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); p.arguments = ["--child", at.path, inputFile.path, mode]
            p.standardOutput = Pipe(); p.standardError = Pipe(); try p.run(); return p
        }
        let restoredProcess = try child("restore", root); restoredProcess.waitUntilExit()
        try check(restoredProcess.terminationStatus == 0, "subprocess restore retains original intent unknown")
        let competingRoot = root.appendingPathComponent("competing")
        _ = try WeeklyJournal(root: competingRoot, scope: base.scope)
        let p1 = try child("begin", competingRoot), p2 = try child("begin", competingRoot)
        p1.waitUntilExit(); p2.waitUntilExit()
        try check([p1.terminationStatus, p2.terminationStatus].sorted() == [0, 2], "two processes one weekly pending")
        let first = try journal.observe(complete)
        let restored = try WeeklyJournal(root: root, scope: base.scope)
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
            try restored.acknowledge(final) { authorizations += 1; throw WeeklyCoreFailure.staleObservation }
        }
        let afterDeniedAuth = try restored.snapshot()
        try check(authorizations == 1 && afterDeniedAuth == beforeAuth, "denied authorization leaves original pending record")
        try restored.acknowledge(final) { authorizations += 1 }
        let afterAllowedAuth = try restored.snapshot()!
        try check(authorizations == 2 && afterAllowedAuth.acknowledged, "authorized explicit acknowledgement")
        rejects("stale ack never authorizes") { try restored.acknowledge(final) { authorizations += 1 } }
        try check(authorizations == 2, "stale authorizer never called")
        try check(try journal.pendingIntent() == nil, "ack persisted")
        let acknowledged = try WeeklyJournal(root: root, scope: base.scope).snapshot()!
        try check(acknowledged.acknowledged && acknowledged.intent == base, "acknowledged restart differs from empty")
        try check(acknowledged.revision > originalSnapshot.revision && !originalSnapshot.acknowledged, "prior snapshot remains immutable")
        let other = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: 2)
        try check(try WeeklyJournal(root: root, scope: other).snapshot() == nil, "account scoping")
        let anotherOrigin = try JournalScope(applicationBase: URL(string: "https://other.test/api/v1/")!, accountID: 1)
        try check(try WeeklyJournal(root: root, scope: anotherOrigin).snapshot() == nil, "origin scoping")
        rejects("cannot begin other account intent") { try WeeklyJournal(root: root, scope: other).begin(base) }
        try journal.begin(base)
        let record = root.appendingPathComponent("weekly-v1-" + base.scope.storageKey + ".json")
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
