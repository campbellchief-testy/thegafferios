import Foundation
import Darwin

@main struct AdmissionTests {
    static var checks = 0
    static let scope = try! JournalScope(applicationBase: URL(string: "https://example.test/")!, accountID: 1)
    static let key = "01234567-89ab-4cde-8fab-0123456789ab"
    static func check(_ value: Bool, _ name: String) { checks += 1; precondition(value, name) }
    static func rejects(_ name: String, _ body: () throws -> Void) { checks += 1; do { try body(); fatalError(name) } catch {} }
    static func rejected(_ name: String, _ body: () async throws -> Void) async { checks += 1; do { try await body(); fatalError(name) } catch {} }
    static func intent() throws -> MatchIntent {
        try MatchIntent(scope: scope, careerID: 7, input: ["operation_id": key, "expected_version": 3, "fixture_index": -4,
            "playback_mode": "full", "formation": "4-4-2-standard", "starting": Array(0...10), "bench": [11,12], "tactics": [:], "individual_tactics": [:]])
    }
    static func main() async throws {
        if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "--child" {
            do {
                let root = URL(fileURLWithPath: CommandLine.arguments[2])
                let admission = try NativeCommandAdmission(directory: root, scope: scope)
                if CommandLine.arguments[3] == "match" { _ = try admission.beginMatch(intent()) }
                else { _ = try await LoadJournal(directory: root, scope: scope, admission: admission).prepare(LoadIntent(scope: scope, careerID: 7, idempotencyKey: key)) }
                exit(0)
            } catch { exit(2) }
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func area(_ name: String) -> URL { root.appendingPathComponent(name) }
        let loadIntent = try LoadIntent(scope: scope, careerID: 7, idempotencyKey: key)
        let matchIntent = try intent()

        let first = try NativeCommandAdmission(directory: area("load-first"), scope: scope)
        let loads = try LoadJournal(directory: area("load-first"), scope: scope, admission: first)
        let prepared = try await loads.prepare(loadIntent)
        rejects("prepared load blocks match") { _ = try first.beginMatch(matchIntent) }
        check(try first.matchSnapshot() == nil, "rejection writes no match")
        let dispatched = try await loads.markDispatched(revision: prepared.revision)
        rejects("dispatched load blocks match") { _ = try first.beginMatch(matchIntent) }
        var consumed = 0
        try first.authorizeLoadDispatch(intent: loadIntent, revision: dispatched.revision) { consumed += 1 }
        check(consumed == 1, "exact dispatched load authorizes once at permit seam")
        rejects("stale revision cannot consume") { try first.authorizeLoadDispatch(intent: loadIntent, revision: prepared.revision) { consumed += 1 } }
        check(consumed == 1, "stale check has no permit effect")
        let unknown = try await loads.markUnknown(revision: dispatched.revision)
        rejects("unknown load blocks match") { _ = try first.beginMatch(matchIntent) }
        let observation = try await loads.beginObservation(revision: unknown.revision)
        let loadReceipt: [String:Any] = ["schema_version":1,"family":"career-load","account_id":1,"career_id":7,"idempotency_key":key,
            "intent_sha256":loadIntent.digest,"status":"completed","effect":["credits_consumed":1,"balance_after_load":1,"unlimited":false],"completed_at":"2026-12-08T12:00:00Z"]
        try await loads.observe(observation, sourceScope: scope, receiptData: JSONSerialization.data(withJSONObject: loadReceipt))
        let confirmed = try await loads.acknowledge(observation, currentScope: scope)
        rejects("confirmed awaiting free continuation blocks match") { _ = try first.beginMatch(matchIntent) }
        _ = try await loads.consumeContinuation(revision: confirmed.revision)
        let matchRecord = try first.beginMatch(matchIntent)
        check(matchRecord.intent == matchIntent && !matchRecord.acknowledged, "consumed load admits actual match")
        await rejected("unresolved match blocks next load") { _ = try await loads.prepare(loadIntent) }
        rejects("unresolved match blocks another match") { _ = try first.beginMatch(matchIntent) }
        var matchDispatches = 0
        try first.authorizeMatchDispatch(intent: matchIntent, revision: matchRecord.revision) { matchDispatches += 1 }
        let lookup = try first.beginMatchObservation()
        rejects("observation invalidates old dispatch revision") { try first.authorizeMatchDispatch(intent: matchIntent, revision: matchRecord.revision) { matchDispatches += 1 } }
        check(matchDispatches == 1, "old match revision no dispatch")

        let fixtureURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let vectors = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtureURL)) as! [String:Any]
        let effect = (vectors["cases"] as! [[String:Any]])[0]["effect"]!
        let receipt: [String:Any] = ["schema_version":1,"family":"career-match","account_id":1,"career_id":7,"operation_id":key,
            "intent_sha256":matchIntent.digest,"expected_version":3,"result_version":4,"status":"completed","effect":effect,"completed_at":"2026-12-08T12:00:00.000001Z"]
        let candidate = try first.observeMatch(lookup, data: JSONSerialization.data(withJSONObject: receipt))
        rejects("invalid view fence cannot acknowledge") { try first.acknowledgeMatch(candidate) { throw JournalFailure.staleReceipt } }
        check(try first.matchSnapshot()?.acknowledged == false, "failed fence writes no acknowledgement")
        try first.acknowledgeMatch(candidate) {}
        check(try first.matchSnapshot()?.acknowledged == true, "latest valid receipt acknowledged")
        _ = try await loads.prepare(loadIntent)
        check(try await loads.snapshot()?.phase == .prepared, "acknowledged match permits next load")

        let other = try NativeCommandAdmission(directory: area("rejected"), scope: scope)
        let rejectedLoads = try LoadJournal(directory: area("rejected"), scope: scope, admission: other)
        let rejectedRecord = try await rejectedLoads.prepare(loadIntent)
        _ = try await rejectedLoads.recordRejection(revision: rejectedRecord.revision, reason: .preDispatchValidation)
        rejects("retained rejection blocks match") { _ = try other.beginMatch(matchIntent) }
        let independent = try NativeCommandAdmission(directory: area("rejected"), scope: JournalScope(applicationBase: URL(string:"https://example.test/")!, accountID:2))
        check(try independent.matchSnapshot() == nil, "different account remains isolated")
        let blocker = try AtomicJournalFile(root: area("busy"), key: "command-admission-v1-" + scope.storageKey)
        let busy = try NativeCommandAdmission(directory: area("busy"), scope: scope)
        try blocker.locked { rejects("busy shared lock fails closed") { _ = try busy.beginMatch(matchIntent) } }
        check(try busy.matchSnapshot() == nil, "busy admission persisted no intent")

        let corruptArea = area("corrupt")
        let corruptAdmission = try NativeCommandAdmission(directory: corruptArea, scope: scope)
        let corruptLoads = try LoadJournal(directory: corruptArea, scope: scope, admission: corruptAdmission)
        _ = try await corruptLoads.prepare(loadIntent)
        try Data("torn".utf8).write(to: corruptArea.appendingPathComponent(scope.storageKey + ".json"))
        rejects("corrupt other-family disk state fails closed") { _ = try corruptAdmission.beginMatch(matchIntent) }
        check(try corruptAdmission.matchSnapshot() == nil, "corrupt load never admits match")

        let orderArea = area("lock-order")
        let ordered = try NativeCommandAdmission(directory: orderArea, scope: scope)
        let foreignLoadLock = try AtomicJournalFile(root: orderArea, key: scope.storageKey)
        try foreignLoadLock.locked { rejects("held journal lock fails without deadlock") { _ = try ordered.beginMatch(matchIntent) } }
        _ = try ordered.beginMatch(matchIntent)
        check(try ordered.matchSnapshot()?.intent == matchIntent, "busy failure releases shared admission")

        let equivalent = try JournalScope(applicationBase: URL(string:"HTTPS://EXAMPLE.TEST:443")!, accountID:1)
        let sameAdmission = try NativeCommandAdmission(directory: orderArea, scope: equivalent)
        let sameLoad = try LoadJournal(directory: orderArea, scope: equivalent, admission: sameAdmission)
        await rejected("equivalent origin cannot bypass cross-family pending") { _ = try await sameLoad.prepare(loadIntent) }

        for i in 0..<4 {
            let at = area("race-\(i)")
            func child(_ family: String) throws -> Process {
                let p = Process(); p.executableURL = URL(fileURLWithPath:CommandLine.arguments[0]); p.arguments = ["--child",at.path,family]
                p.standardOutput = Pipe(); p.standardError = Pipe(); try p.run(); return p
            }
            let a = try child("load"), b = try child("match"); a.waitUntilExit(); b.waitUntilExit()
            check([a.terminationStatus,b.terminationStatus].filter({$0 == 0}).count == 1,"one process wins cross-family race")
            let admission = try NativeCommandAdmission(directory: at, scope: scope)
            let pendingLoad = try LoadJournal.readSnapshot(directory: at, scope: scope)?.blocksNewIntent == true
            let pendingMatch = try admission.matchSnapshot()?.acknowledged == false
            check(pendingLoad != pendingMatch,"exactly one durable pending family")
        }
        print("Native command admission: \(checks) checks PASS")
    }
}
