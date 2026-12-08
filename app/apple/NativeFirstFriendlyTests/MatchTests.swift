import Foundation
import Darwin

@main struct MatchTests {
    static var checks = 0
    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        checks += 1; guard try condition() else { fatalError(message) }
    }
    static func rejects(_ message: String, _ action: () throws -> Void) {
        checks += 1
        do { try action() } catch { return }; fatalError("accepted: " + message)
    }
    static func json(_ object: Any) throws -> Data { try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]) }
    static func main() throws {
        if CommandLine.arguments[1] == "--child" {
            let root = URL(fileURLWithPath: CommandLine.arguments[2])
            let scope = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: 1)
            let journal: MatchJournal
            do { journal = try MatchJournal(root: root, scope: scope) } catch JournalFailure.busy { exit(2) }
            let input = try MatchJSON.parse(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3])))
            let intent = try MatchIntent(scope: scope, careerID: 7, input: input)
            if CommandLine.arguments[4] == "restore" {
                guard try journal.pendingIntent() == intent else { exit(3) }; print("restored unknown " + intent.digest)
            } else {
                do { try journal.begin(intent); print("created") } catch MatchCoreFailure.pending { exit(2) } catch JournalFailure.busy { exit(2) }
            }
            return
        }
        let fixtures = URL(fileURLWithPath: CommandLine.arguments[1])
        let intentVectors = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtures.appendingPathComponent("match-intent-vectors.json"))) as! [String: Any]
        let vectors = intentVectors["vectors"] as! [[String: Any]]
        var base: MatchIntent!, baseInput: [String: Any] = [:]
        for v in vectors {
            var input = v["input"] as! [String: Any]
            let account = input.removeValue(forKey: "account_id") as! Int, career = input.removeValue(forKey: "career_id") as! Int
            let scope = try JournalScope(applicationBase: URL(string: "https://example.test/api/v1/")!, accountID: account)
            let intent = try MatchIntent(scope: scope, careerID: career, input: input)
            try check(intent.preimage == v["preimage_ascii"] as! String, "intent preimage \(v["name"]!)")
            try check(intent.digest == v["intent_sha256"] as! String, "intent digest")
            let body = try JSONSerialization.jsonObject(with: intent.submissionJSON) as! [String: Any]
            try check(try MatchIntent(scope: scope, careerID: career, input: body).digest == intent.digest, "effective submission identity")
            if base == nil { base = intent; baseInput = input }
        }
        for value: Any in [true, 1.5, "3", NSNull(), 9_007_199_254_740_992] {
            var input = baseInput; input["expected_version"] = value
            rejects("strict integer") { _ = try MatchIntent(scope: base.scope, careerID: base.careerID, input: input) }
        }
        for (field, value): (String, Any) in [("unknown", 1), ("tactics", ["passing": NSNull()]), ("tactics", ["unknown": "a"]), ("starting", Array(repeating: 1, count: 11)), ("bench", Array(0...5)), ("individual_tactics", ["01": [:]]), ("planned_substitutions", [["outgoing_player_key": 1, "incoming_player_key": 2, "earliest_minute": 121]])] {
            var input = baseInput; input[field] = value
            rejects("invalid selection \(field)") { _ = try MatchIntent(scope: base.scope, careerID: base.careerID, input: input) }
        }
        var trailingUUID = baseInput; trailingUUID["operation_id"] = (baseInput["operation_id"] as! String) + "\n"
        rejects("UUID trailing newline") { _ = try MatchIntent(scope: base.scope, careerID: base.careerID, input: trailingUUID) }
        rejects("uint64 overflow") { _ = try MatchJSON.integer(NSNumber(value: UInt64.max), min: -4) }
        for literal in ["1.0", "1e0", "true", "\"1\""] {
            let o = try MatchJSON.parse(Data("{\"n\":\(literal)}".utf8))
            rejects("raw JSON strict integer \(literal)") { _ = try MatchJSON.integer(o["n"]) }
        }
        var arbitraryUUID = baseInput; arbitraryUUID["operation_id"] = "ABCDEF01-ABCD-0000-0000-ABCDEF012345"
        try check(try MatchIntent(scope: base.scope, careerID: base.careerID, input: arbitraryUUID).operationID == arbitraryUUID["operation_id"] as! String, "UUID exact case and no version restriction")
        let reportVectors = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtures.appendingPathComponent("match-report-identity-vectors.json"))) as! [String: Any]
        let cases = reportVectors["cases"] as! [[String: Any]]
        for v in cases {
            let effect = try MatchEffect(object: v["effect"] as! [String: Any])
            try effect.validateActionIDs(v["ordered_action_ids"] as! [String])
            try check(effect.reportPreimage == v["report_preimage_ascii"] as! String, "report preimage \(v["name"]!)")
            try check(try MatchJSON.preimage("career-match-actions:v1", v["ordered_action_ids"] as! [String]) == v["action_preimage_ascii"] as! String, "action preimage")
        }
        let effect = cases[0]["effect"] as! [String: Any]
        var receipt: [String: Any] = ["schema_version": 1, "family": "career-match", "account_id": base.scope.accountID, "career_id": base.careerID, "operation_id": base.operationID, "intent_sha256": base.digest, "expected_version": base.expectedVersion, "result_version": base.expectedVersion + 1, "status": "completed", "effect": effect, "completed_at": "2026-12-07T12:00:00.000001Z"]
        let complete = try json(receipt)
        let raw = String(data: complete, encoding: .utf8)!
        for duplicate in ["\"status\":\"completed\",", "\"stat\\u0075s\":\"completed\","] {
            rejects("duplicate receipt key") { _ = try MatchReceipt(data: Data(("{" + duplicate + raw.dropFirst()).utf8), matching: base) }
        }
        var badEffect = effect; badEffect["final_seed"] = 65536
        rejects("seed overflow") { _ = try MatchEffect(object: badEffect) }
        badEffect = effect; badEffect["report_identity_sha256"] = String(repeating: "0", count: 64)
        rejects("effect identity mismatch") { _ = try MatchEffect(object: badEffect) }
        rejects("action order mismatch") { try MatchEffect(object: effect).validateActionIDs(["A002", "A001"]) }
        try check(try MatchReceipt(data: complete, matching: base).completed, "complete receipt")
        for key in receipt.keys {
            var changed = receipt; changed.removeValue(forKey: key)
            rejects("missing receipt field") { _ = try MatchReceipt(data: json(changed), matching: base) }
        }
        for (key, value): (String, Any) in [("extra", 1), ("account_id", 2), ("result_version", 99), ("intent_sha256", String(repeating: "0", count: 64)), ("completed_at", "2026-02-30T12:00:00.000001Z"), ("expected_version", true)] {
            var changed = receipt; changed[key] = value
            rejects("tampered receipt \(key)") { _ = try MatchReceipt(data: json(changed), matching: base) }
        }
        for key in effect.keys {
            var changed = effect; changed.removeValue(forKey: key)
            rejects("missing effect field") { _ = try MatchEffect(object: changed) }
        }
        for key in ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"] { receipt[key] = NSNull() }; receipt["status"] = "not_observed"
        let absent = try json(receipt)
        try check(try !MatchReceipt(data: absent, matching: base).completed, "not observed exact nulls")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = try MatchJournal(root: root, scope: base.scope)
        try check(try journal.snapshot() == nil, "empty snapshot has no record")
        try journal.begin(base)
        let preparedSnapshot = try journal.snapshot()!
        try check(preparedSnapshot.intent == base && !preparedSnapshot.acknowledged, "pending snapshot retains intent")
        let inputFile = root.appendingPathComponent("synthetic-input.json")
        try base.submissionJSON.write(to: inputFile)
        func child(_ mode: String, _ at: URL) throws -> Process {
            let p = Process(); p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); p.arguments = ["--child", at.path, inputFile.path, mode]
            p.standardOutput = Pipe(); p.standardError = Pipe(); try p.run(); return p
        }
        let process = try child("restore", root); process.waitUntilExit()
        try check(process.terminationStatus == 0, "process restored original intent without observation")
        let competingRoot = root.appendingPathComponent("competing")
        // Initialize the directory before racing record creation, preserving the existing file utility's scope.
        _ = try MatchJournal(root: competingRoot, scope: base.scope)
        let p1 = try child("begin", competingRoot), p2 = try child("begin", competingRoot)
        p1.waitUntilExit(); p2.waitUntilExit()
        try check([p1.terminationStatus, p2.terminationStatus].sorted() == [0, 2], "two processes admit only one pending match")
        try check((try FileManager.default.attributesOfItem(atPath: root.path)[.posixPermissions] as! NSNumber).intValue == 0o700, "private directory")
        rejects("one pending") { try journal.begin(base) }
        let observation = try journal.observe(complete)
        let restored = try MatchJournal(root: root, scope: base.scope)
        try check(try restored.pendingIntent() == base, "restore exact intent")
        try check(try restored.snapshot() == journal.snapshot(), "restore pending immutable snapshot")
        rejects("restore unknown") { try restored.acknowledge(observation) }
        _ = try journal.observe(absent)
        rejects("not observed invalidates") { try journal.acknowledge(observation) }
        let next = try journal.observe(complete)
        rejects("failed observation") { _ = try journal.observe(nil) }
        rejects("failure invalidates completed") { try journal.acknowledge(next) }
        let crossInstance = try journal.observe(complete)
        rejects("other instance failed lookup") { _ = try restored.observe(nil) }
        rejects("other instance failure invalidates") { try journal.acknowledge(crossInstance) }
        let olderLookup = try journal.beginObservation()
        let newerLookup = try restored.beginObservation()
        rejects("late response cannot supersede newer lookup") { _ = try journal.observe(olderLookup, receiptData: complete) }
        _ = try restored.observe(newerLookup, receiptData: absent)
        rejects("other instance absence invalidates") { try journal.acknowledge(crossInstance) }
        for lateData in [nil, complete] as [Data?] {
            let stale = try journal.beginObservation()
            let currentLookup = try journal.beginObservation()
            let current = try journal.observe(currentLookup, receiptData: complete)
            rejects("late earlier callback rejected") { _ = try journal.observe(stale, receiptData: lateData) }
            try journal.acknowledge(current)
            try check(try journal.snapshot()!.acknowledged, "late earlier callback preserves newer acknowledgement")
            try journal.begin(base)
        }
        let sameLookup = try journal.beginObservation()
        let sameCompleted = try journal.observe(sameLookup, receiptData: complete)
        rejects("current lookup failed callback") { _ = try journal.observe(sameLookup, receiptData: nil) }
        rejects("current failure invalidates candidate") { try journal.acknowledge(sameCompleted) }
        let final = try restored.observe(complete)
        try restored.acknowledge(final)
        rejects("other instance observation stale") { try journal.acknowledge(observation) }
        try check(try journal.pendingIntent() == nil, "ack persisted")
        let acknowledgedSnapshot = try MatchJournal(root: root, scope: base.scope).snapshot()!
        try check(acknowledgedSnapshot.acknowledged && acknowledgedSnapshot.intent == base, "acknowledged restart differs from empty")
        try check(acknowledgedSnapshot.revision > preparedSnapshot.revision, "immutable old snapshot retains earlier revision")
        try journal.begin(base)
        let record = root.appendingPathComponent("match-v1-" + base.scope.storageKey + ".json")
        var envelope = try JSONSerialization.jsonObject(with: Data(contentsOf: record)) as! [String: Any]
        envelope["checksum"] = String(repeating: "0", count: 64)
        try json(envelope).write(to: record)
        rejects("checksum fail closed") { _ = try MatchJournal(root: root, scope: base.scope) }
        rejects("cannot replace corrupt pending") { try journal.begin(base) }
        print("PASS \(checks) checks, \(vectors.count) intent goldens, \(cases.count) report/action goldens; pure 016A only")
    }
}
