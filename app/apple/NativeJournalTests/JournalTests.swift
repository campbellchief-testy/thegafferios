import Foundation
import Darwin

private enum TestFailure: Error { case assertion(String) }
private func check(_ condition: Bool, _ label: String) throws { if !condition { throw TestFailure.assertion(label) } }
private func rejected(_ expected: JournalFailure? = nil, _ action: () async throws -> Void) async throws {
    do { try await action(); throw TestFailure.assertion("expected journal rejection") }
    catch let error as JournalFailure { if let expected { try check(error == expected, "expected \(expected.rawValue), received \(error.rawValue)") } }
}
private let fixtureKey = "01234567-89ab-4cde-8fab-0123456789ab"
private func scope(_ account: Int = 1, _ base: String = "https://example.test/game/") throws -> JournalScope {
    try JournalScope(applicationBase: URL(string: base)!, accountID: account)
}
private func receipt(_ intent: LoadIntent, _ overrides: [String: Any] = [:]) throws -> Data {
    var object: [String: Any] = ["schema_version": 1, "family": "career-load", "account_id": intent.scope.accountID,
        "career_id": intent.careerID, "idempotency_key": intent.idempotencyKey, "intent_sha256": intent.digest,
        "status": "completed", "effect": ["credits_consumed": 1, "balance_after_load": 4, "unlimited": false], "completed_at": "2026-12-07T10:00:00Z"]
    overrides.forEach { object[$0.key] = $0.value }
    return try JSONSerialization.data(withJSONObject: object)
}
private func runChild(_ action: String, _ directory: URL) throws -> Int32 {
    let child = Process(); child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    child.arguments = ["--child", action, directory.path]
    child.standardOutput = FileHandle.nullDevice; child.standardError = FileHandle.nullDevice
    try child.run(); child.waitUntilExit(); return child.terminationStatus
}

@main
private struct JournalTests {
    static func main() async {
        do {
            if CommandLine.arguments.count == 4 && CommandLine.arguments[1] == "--child" {
                let journal = try LoadJournal(directory: URL(fileURLWithPath: CommandLine.arguments[3]), scope: scope())
                switch CommandLine.arguments[2] {
                case "prepare-crash": _ = try await journal.prepare(LoadIntent(scope: scope(), careerID: 7, idempotencyKey: fixtureKey))
                case "unknown-crash":
                    let current = try await journal.snapshot()!
                    _ = try await journal.markUnknown(revision: current.revision)
                case "confirm-crash":
                    let current = try await journal.snapshot()!
                    let token = try await journal.beginObservation(revision: current.revision)
                    try await journal.observe(token, sourceScope: try scope(), receiptData: receipt(current.intent))
                    _ = try await journal.acknowledge(token, currentScope: try scope())
                case "consume-crash": _ = try await journal.consumeContinuation(revision: journal.snapshot()!.revision)
                case "inspect":
                    let current = try await journal.snapshot()!
                    try check(current.blocksNewIntent, "child restored lock")
                    _exit(0)
                default: _exit(3)
                }
                // Deliberately terminate without application shutdown or Swift cleanup after durable boundary.
                kill(getpid(), SIGKILL); _exit(4)
            }
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-journal-tests-" + UUID().uuidString)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            defer { try? FileManager.default.removeItem(at: root) }
            var count = 0
            let vectorsData = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
            try check(journalSHA256(vectorsData) == "bda4b4ce83ae7f5a629dfa6c5ab77f4ff20f3b0af8d006411da4847967bd39e0", "byte-identical shared vectors")
            let vectors = (try JSONSerialization.jsonObject(with: vectorsData) as! [String: Any])["vectors"] as! [[String: Any]]
            for vector in vectors {
                let candidate = try LoadIntent(scope: scope(vector["account_id"] as! Int), careerID: vector["career_id"] as! Int, idempotencyKey: vector["idempotency_key"] as! String)
                try check(candidate.digest == vector["intent_sha256"] as! String && LoadIntent.preimage(accountID: candidate.scope.accountID, careerID: candidate.careerID, key: candidate.idempotencyKey) == vector["preimage_utf8"] as! String, "shared digest vector"); count += 1
            }
            let intent = try LoadIntent(scope: scope(), careerID: 7, idempotencyKey: fixtureKey)
            for bad in [0, -1, 9_007_199_254_740_992] {
                do { _ = try scope(bad); throw TestFailure.assertion("invalid account accepted") } catch is JournalFailure { count += 1 }
                do { _ = try LoadIntent(scope: scope(), careerID: bad, idempotencyKey: fixtureKey); throw TestFailure.assertion("invalid career accepted") } catch is JournalFailure { count += 1 }
            }
            for base in ["https://user:secret@example.test/", "https://example.test/game/?x=1", "https://example.test/Game/../", "https://example.test/%67ame/", "http://example.test/", "https://example.test/game//#fragment"] {
                do { _ = try scope(1, base); throw TestFailure.assertion("ambiguous scope accepted") } catch is JournalFailure { count += 1 }
            }
            let canonical = try scope(1, "HTTPS://EXAMPLE.TEST:443/game")
            try check(canonical == intent.scope, "equivalent spelling uses same scope"); count += 1
            try check(try scope(1, "https://example.test/Game/") != intent.scope, "case-sensitive prefix retained"); count += 1
            let directory = root.appendingPathComponent("main")
            let journal = try LoadJournal(directory: directory, scope: scope())
            let prepared = try await journal.prepare(intent)
            try check(prepared.phase == .prepared && prepared.requiresReconciliation, "prepared durable boundary remains unresolved"); count += 1
            let restarted = try LoadJournal(directory: directory, scope: canonical)
            try check(try await restarted.snapshot()?.intent == intent, "fresh instance restores exact intent"); count += 1
            try await rejected(.pendingOutcome) { _ = try await restarted.prepare(intent) }; count += 1
            try await rejected(.pendingOutcome) { _ = try await restarted.markDispatched(revision: prepared.revision) }; count += 1
            let sent = try await journal.markDispatched(revision: prepared.revision)
            let unknown = try await journal.markUnknown(revision: sent.revision)
            try check(unknown.phase == .unknown, "uncertain dispatch stays durable"); count += 1
            try check(try runChild("inspect", directory) == 0, "separate process restores pending intent"); count += 1
            for separate in [try scope(2), try scope(1, "https://other.test/game/"), try scope(1, "https://example.test/Game/")] {
                let other = try LoadJournal(directory: directory, scope: separate)
                try check(try await other.snapshot() == nil, "account/server/prefix isolated"); count += 1
            }
            try check(try await journal.snapshot()?.phase == .unknown, "switching scopes cannot erase original pending intent"); count += 1
            let first = try await journal.beginObservation(revision: unknown.revision)
            try await journal.observe(first, sourceScope: try scope(), receiptData: receipt(intent))
            let newer = try await restarted.beginObservation(revision: unknown.revision)
            try await rejected(.receiptRequired) { try await restarted.observe(newer, sourceScope: try scope(), receiptData: nil) }; count += 1
            try await rejected(.staleReceipt) { _ = try await journal.acknowledge(first, currentScope: try scope()) }; count += 1
            let negative = try await journal.beginObservation(revision: unknown.revision)
            try await rejected(.receiptRequired) { try await journal.observe(negative, sourceScope: try scope(), receiptData: receipt(intent, ["status": "not_observed", "effect": NSNull(), "completed_at": NSNull()])) }; count += 1
            try await rejected(.receiptRequired) { _ = try await journal.acknowledge(negative, currentScope: try scope()) }; count += 1
            for override: [String: Any] in [["schema_version": true], ["family": "match"], ["account_id": true], ["career_id": 8], ["idempotency_key": fixtureKey.uppercased()], ["intent_sha256": String(repeating: "0", count: 64)], ["status": "failed"], ["completed_at": "2026-12-07T10:00:00+01:00"], ["completed_at": "2026-02-30T10:00:00Z"], ["effect": ["credits_consumed": 0, "balance_after_load": 4, "unlimited": false]], ["effect": ["credits_consumed": 1, "balance_after_load": 4, "unlimited": 0]], ["unexpected": 1]] {
                let observation = try await journal.beginObservation(revision: unknown.revision)
                try await rejected(.receiptRequired) { try await journal.observe(observation, sourceScope: try scope(), receiptData: receipt(intent, override)) }; count += 1
                try await rejected(.receiptRequired) { _ = try await journal.acknowledge(observation, currentScope: try scope()) }; count += 1
            }
            let crossContext = try await journal.beginObservation(revision: unknown.revision)
            try await rejected(.staleReceipt) { try await journal.observe(crossContext, sourceScope: scope(1, "https://other.test/game/"), receiptData: receipt(intent)) }; count += 1
            let beforeSwitch = try await journal.beginObservation(revision: unknown.revision)
            try await journal.observe(beforeSwitch, sourceScope: scope(), receiptData: receipt(intent))
            try await rejected(.staleReceipt) { _ = try await journal.acknowledge(beforeSwitch, currentScope: scope(2)) }; count += 1
            try await rejected(.receiptRequired) { _ = try await journal.acknowledge(beforeSwitch, currentScope: scope()) }; count += 1
            let beforeLogout = try await journal.beginObservation(revision: unknown.revision)
            try await journal.observe(beforeLogout, sourceScope: scope(), receiptData: receipt(intent))
            try await restarted.invalidateObservation(revision: unknown.revision)
            try await rejected(.staleReceipt) { _ = try await journal.acknowledge(beforeLogout, currentScope: scope()) }; count += 1
            try check(try await journal.snapshot()?.intent == intent, "context invalidation preserves unresolved intent"); count += 1
            let latest = try await journal.beginObservation(revision: unknown.revision)
            try await journal.observe(latest, sourceScope: try scope(), receiptData: receipt(intent, ["effect": ["credits_consumed": 0, "balance_after_load": 4, "unlimited": true]]))
            let confirmed = try await journal.acknowledge(latest, currentScope: try scope())
            try check(confirmed.phase == .confirmed && !confirmed.requiresReconciliation && confirmed.blocksNewIntent, "confirmed receipt permits only noncharging continuation"); count += 1
            let reopened = try LoadJournal(directory: directory, scope: scope())
            try check(try await reopened.snapshot()?.resolution?.effect?.unlimited == true, "confirmed resolution survives new instance"); count += 1
            try await rejected(.pendingOutcome) { _ = try await reopened.prepare(intent) }; count += 1
            _ = try await reopened.consumeContinuation(revision: confirmed.revision)
            let fresh = try await reopened.prepare(intent)
            try check(fresh.revision > confirmed.revision && fresh.phase == .prepared, "new intent only after explicit noncharging continuation consumed"); count += 1
            let rejectedRecord = try await reopened.recordRejection(revision: fresh.revision, reason: .preDispatchValidation)
            try check(rejectedRecord.phase == .rejected && rejectedRecord.blocksNewIntent, "known rejection retained distinctly without unknown release"); count += 1

            for boundary in ["prepare-crash", "unknown-crash", "confirm-crash", "consume-crash"] {
                let crashDirectory = root.appendingPathComponent("crash")
                let exitStatus = try runChild(boundary, crashDirectory)
                try check(exitStatus == SIGKILL, "child killed at durable boundary"); count += 1
                let current = try LoadJournal(directory: crashDirectory, scope: scope())
                let state = try await current.snapshot()!
                let expected: LoadPhase = boundary == "prepare-crash" ? .prepared : boundary == "unknown-crash" ? .unknown : boundary == "confirm-crash" ? .confirmed : .consumed
                try check(state.phase == expected && (state.phase == .consumed || state.blocksNewIntent), "correct state survives process death"); count += 1
            }
            let corruptDir = root.appendingPathComponent("corrupt")
            let corrupt = try LoadJournal(directory: corruptDir, scope: scope())
            _ = try await corrupt.prepare(intent)
            let recordURL = corruptDir.appendingPathComponent(intent.scope.storageKey + ".json")
            try Data("{torn".utf8).write(to: recordURL)
            try await rejected(.corrupt) { _ = try await corrupt.snapshot() }; count += 1
            try FileManager.default.removeItem(at: recordURL)
            try await rejected(.persistenceFailed) { _ = try await corrupt.prepare(intent) }; count += 1
            print("Journal durable, receipt, crash and corruption checks passed; testing inaccessible store.")
            let writeDir = root.appendingPathComponent("unwritable")
            let noWrite = try LoadJournal(directory: writeDir, scope: scope())
            chmod(writeDir.path, 0o500)
            try await rejected { _ = try await noWrite.prepare(intent) }; count += 1
            chmod(writeDir.path, 0o700)
            try await rejected(.persistenceFailed) { _ = try await noWrite.prepare(intent) }; count += 1
            for phase in [LoadPhase.prepared, .confirmed] {
                let failureDir = root.appendingPathComponent("write-" + phase.rawValue)
                let active = try LoadJournal(directory: failureDir, scope: scope())
                var saved = try await active.prepare(intent)
                if phase == .confirmed {
                    let token = try await active.beginObservation(revision: saved.revision)
                    try await active.observe(token, sourceScope: try scope(), receiptData: receipt(intent))
                    saved = try await active.acknowledge(token, currentScope: try scope())
                }
                chmod(failureDir.path, 0o500)
                if phase == .confirmed {
                    try await rejected(.persistenceFailed) { _ = try await active.consumeContinuation(revision: saved.revision) }
                } else {
                    try await rejected(.persistenceFailed) { _ = try await active.markUnknown(revision: saved.revision) }
                }
                count += 1
                chmod(failureDir.path, 0o700)
                let recovered = try LoadJournal(directory: failureDir, scope: scope())
                try check(try await recovered.snapshot()?.phase == phase, "failed replacement preserves previous durable lock or continuation"); count += 1
                try await rejected(.persistenceFailed) { _ = try await active.snapshot() }; count += 1
            }
            let permissionDir = root.appendingPathComponent("read-denied")
            let permissionJournal = try LoadJournal(directory: permissionDir, scope: scope())
            _ = try await permissionJournal.prepare(intent)
            let permissionFile = permissionDir.appendingPathComponent(intent.scope.storageKey + ".json")
            chmod(permissionFile.path, 0o200)
            try await rejected(.inaccessible) { _ = try await permissionJournal.snapshot() }; count += 1
            chmod(permissionFile.path, 0o600)
            try await rejected(.persistenceFailed) { _ = try await permissionJournal.snapshot() }; count += 1
            let lockFD = open(directory.appendingPathComponent(intent.scope.storageKey + ".lock").path, O_RDWR)
            guard lockFD >= 0 else { throw TestFailure.assertion("open controlled lock") }
            guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { throw TestFailure.assertion("take controlled lock") }
            try check(try runChild("inspect", directory) == 1, "cross-process lock denies simultaneous access"); count += 1
            flock(lockFD, LOCK_UN); close(lockFD)
            try check(try runChild("inspect", directory) == 0, "lock releases across process boundary"); count += 1
            let link = root.appendingPathComponent("symlink")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: directory)
            try await rejected(.inaccessible) { _ = try LoadJournal(directory: link, scope: scope()) }; count += 1
            let wrongScopeDir = root.appendingPathComponent("wrong-scope")
            let wrong = try LoadJournal(directory: wrongScopeDir, scope: scope(2))
            try FileManager.default.copyItem(at: directory.appendingPathComponent(intent.scope.storageKey + ".json"), to: wrongScopeDir.appendingPathComponent(try scope(2).storageKey + ".json"))
            try await rejected(.corrupt) { _ = try await wrong.snapshot() }; count += 1
            let serialized = try String(contentsOf: directory.appendingPathComponent(intent.scope.storageKey + ".json"), encoding: .utf8)
            let envelope = try JSONSerialization.jsonObject(with: Data(serialized.utf8)) as! [String: Any]
            let payloadData = Data(base64Encoded: envelope["payload"] as! String)!
            let payload = String(decoding: payloadData, as: UTF8.self)
            try check(!payload.contains("password") && !payload.contains("Cookie") && !payload.contains("XSRF") && !payload.contains("snapshot"), "serialized journal contains only bounded metadata"); count += 1
            print("PASS native load journal: \(count) checks; real temporary atomic files and SIGKILL subprocess boundaries. No network dispatch, device protection or physical-power-loss claim.")
        } catch { print("FAIL native load journal: \(error)"); exit(1) }
    }
}
