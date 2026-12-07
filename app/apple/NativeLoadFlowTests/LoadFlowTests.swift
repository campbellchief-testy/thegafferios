import Foundation
import Darwin

private enum TestFailure: Error { case assertion(String) }
private func check(_ condition: Bool, _ label: String) throws { if !condition { throw TestFailure.assertion(label) } }
private func fails(_ expected: LoadFlowFailure? = nil, _ action: () async throws -> Void) async throws {
    do { try await action(); throw TestFailure.assertion("expected failure") }
    catch let error as LoadFlowFailure { if let expected { try check(error == expected, "unexpected flow failure") } }
    catch let error as TestFailure { throw error }
    catch { if expected != nil { throw TestFailure.assertion("unexpected failure category") } }
}
private let originalKey = "01234567-89AB-4CDE-8FAB-0123456789AB"
private func fixtureScope(_ user: Int = 1) throws -> JournalScope { try JournalScope(applicationBase: URL(string: "https://example.test/game/")!, accountID: user) }
private func completed(_ intent: LoadIntent) throws -> Data {
    try JSONSerialization.data(withJSONObject: ["schema_version": 1, "family": "career-load", "account_id": intent.scope.accountID,
        "career_id": intent.careerID, "idempotency_key": intent.idempotencyKey, "intent_sha256": intent.digest,
        "status": "completed", "effect": ["credits_consumed": 1, "balance_after_load": 0, "unlimited": false], "completed_at": "2026-12-07T12:00:00Z"])
}
private actor MockPort: LoadSessionPort {
    enum Send { case received, rejected, beforeDispatch, lostAfterDispatch, noConsume, duplicatePermit, contextSwitch, wrongPermit, wrongUUID, wrongRevision, wrongContext, held }
    enum Receipt { case completed, missing, negative, malformed, failure, contextSwitch }
    enum Career { case valid, wrongCareer, booleanVersion, missingState, failure, contextSwitch, held }
    var context: LoadSessionContext?
    var sends = 0, lookups = 0, reads = 0, admissions = 0
    var contexts = 0
    var changeOnContextRead: Int?
    var sendMode: Send = .received
    var receiptMode: Receipt = .completed
    var careerMode: Career = .valid
    var duplicateDenied = false
    var held: CheckedContinuation<Void, Never>?
    var heldCareer: CheckedContinuation<Void, Never>?
    var denyDirectory: URL?
    var denyOnRead: Int?
    var capturedKey: String?
    init(_ context: LoadSessionContext) { self.context = context }
    func set(send: Send) { sendMode = send }
    func set(receipt: Receipt) { receiptMode = receipt }
    func set(career: Career) { careerMode = career }
    func set(context: LoadSessionContext?) { self.context = context }
    func switchOnRead(_ number: Int) { changeOnContextRead = number }
    func denyWrites(_ directory: URL, onContextRead number: Int) { denyDirectory = directory; denyOnRead = number }
    func release() { held?.resume(); held = nil }
    func releaseCareer() { heldCareer?.resume(); heldCareer = nil }
    func statistics() -> [Int] { [admissions, sends, lookups, reads] }
    func verifiedContext() async throws -> LoadSessionContext? {
        contexts += 1
        if contexts == denyOnRead, let denyDirectory { chmod(denyDirectory.path, 0o500) }
        if contexts == changeOnContextRead { context = try LoadSessionContext(scope: fixtureScope(2), epoch: 6) }
        return context
    }
    func dispatchLoad(_ intent: LoadIntent, permit: LoadDispatchPermit) async throws -> LoadDispatchOutcome {
        admissions += 1
        guard let context, context == permit.context else { throw LoadPortFailure.beforeDispatch }
        if sendMode == .beforeDispatch { throw LoadPortFailure.beforeDispatch }
        if sendMode == .noConsume { return .responseReceived }
        if sendMode == .wrongPermit {
            let other = try LoadIntent(scope: intent.scope, careerID: intent.careerID + 1, idempotencyKey: intent.idempotencyKey)
            try permit.consume(intent: other, current: context, revision: permit.journalRevision)
        }
        let selected = sendMode == .wrongUUID ? try LoadIntent(scope: intent.scope, careerID: intent.careerID, idempotencyKey: intent.idempotencyKey.lowercased()) : intent
        let selectedContext = sendMode == .wrongContext ? try LoadSessionContext(scope: context.scope, epoch: context.epoch + 1) : context
        try permit.consume(intent: selected, current: selectedContext, revision: permit.journalRevision + (sendMode == .wrongRevision ? 1 : 0))
        sends += 1; capturedKey = intent.idempotencyKey
        if sendMode == .duplicatePermit {
            do { try permit.consume(intent: intent, current: context, revision: permit.journalRevision) }
            catch LoadFlowFailure.permitUsed { duplicateDenied = true }
        }
        if sendMode == .held { await withCheckedContinuation { held = $0 } }
        if sendMode == .lostAfterDispatch { throw LoadPortFailure.uncertain }
        if sendMode == .contextSwitch { self.context = try LoadSessionContext(scope: context.scope, epoch: context.epoch + 1) }
        return sendMode == .rejected ? .explicitRejection : .responseReceived
    }
    func lookupReceipt(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data? {
        guard context == expected else { throw LoadFlowFailure.contextChanged }
        lookups += 1
        switch receiptMode {
        case .completed: return try completed(intent)
        case .missing: return nil
        case .negative:
            return try JSONSerialization.data(withJSONObject: ["schema_version": 1, "family": "career-load", "account_id": intent.scope.accountID, "career_id": intent.careerID, "idempotency_key": intent.idempotencyKey, "intent_sha256": intent.digest, "status": "not_observed", "effect": NSNull(), "completed_at": NSNull()])
        case .malformed: return Data("{}".utf8)
        case .failure: throw LoadPortFailure.uncertain
        case .contextSwitch: context = try LoadSessionContext(scope: expected.scope, epoch: expected.epoch + 1); return try completed(intent)
        }
    }
    func readSavedCareer(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data {
        guard context == expected else { throw LoadFlowFailure.contextChanged }
        reads += 1
        if careerMode == .held { await withCheckedContinuation { heldCareer = $0 } }
        if careerMode == .failure { throw LoadPortFailure.uncertain }
        if careerMode == .contextSwitch { context = try LoadSessionContext(scope: expected.scope, epoch: expected.epoch + 1) }
        var data: [String: Any] = ["career": ["id": careerMode == .wrongCareer ? 8 : intent.careerID, "version": careerMode == .booleanVersion ? true : 4] as [String: Any], "state": ["week": 1]]
        if careerMode == .missingState { data.removeValue(forKey: "state") }
        return try JSONSerialization.data(withJSONObject: ["data": data])
    }
}

@main
private struct LoadFlowTests {
    static func main() async {
        do {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-load-flow-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: root) }
            func fixture() throws -> (LoadFlow, LoadJournal, MockPort, URL) {
                let directory = root.appendingPathComponent(UUID().uuidString)
                let journal = try LoadJournal(directory: directory, scope: fixtureScope())
                let port = try MockPort(LoadSessionContext(scope: fixtureScope(), epoch: 5))
                return (LoadFlow(journal: journal, port: port), journal, port, directory)
            }
            var checks = 0
            let (flow, journal, port, directory) = try fixture()
            let outcome = try await flow.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
            try check(outcome.phase == .unknown && outcome.intent.idempotencyKey == originalKey, "received POST remains unresolved with exact UUID"); checks += 1
            try check(await port.statistics() == [1, 1, 0, 0], "one admission/dispatch; no automatic lookup/read/retry"); checks += 1
            try await fails { _ = try await flow.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
            try await fails(.unresolved) { _ = try await flow.continueWithoutCharge() }; checks += 1
            let candidate = try await flow.observeReceipt()
            try check(try await journal.snapshot()?.phase == .unknown, "successful lookup alone does not acknowledge"); checks += 1
            let confirmed = try await flow.acknowledge(candidate)
            try check(confirmed.phase == .confirmed, "explicit latest receipt acknowledgement persists confirmation"); checks += 1
            let restored = try LoadFlow(journal: LoadJournal(directory: directory, scope: fixtureScope()), port: port)
            let continuation = try await restored.continueWithoutCharge()
            try check(continuation.careerID == 7 && continuation.version == 4, "restored confirmation resumes through validated free GET"); checks += 1
            let resumedAgain = try await restored.continueWithoutCharge()
            try check(resumedAgain.careerID == 7, "consumed continuation supports free resume after display interruption"); checks += 1
            try check(await port.statistics() == [1, 1, 1, 2], "receipt and repeated free continuation add no load debit attempt"); checks += 1

            for mode in [MockPort.Send.beforeDispatch, .lostAfterDispatch, .noConsume, .contextSwitch] {
                let (subject, storage, adapter, _) = try fixture(); await adapter.set(send: mode)
                try await fails { _ = try await subject.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
                let record = try await storage.snapshot()!
                try check(record.blocksNewIntent && (mode == .beforeDispatch ? record.rejection == .preDispatchValidation : record.phase == .unknown), "fault retains conservative journal state"); checks += 1
                let stats = await adapter.statistics()
                try check(stats[0] == 1 && stats[1] == (mode == .beforeDispatch || mode == .noConsume ? 0 : 1), "fault never automatically retries"); checks += 1
            }
            for mode in [MockPort.Send.rejected, .duplicatePermit] {
                let (subject, storage, adapter, _) = try fixture(); await adapter.set(send: mode)
                let result = try await subject.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
                try check(result.blocksNewIntent, "known rejection/received response do not release pending slot"); checks += 1
                if mode == .duplicatePermit { try check(await adapter.duplicateDenied, "one-use permit rejects duplicate dispatch consumption"); checks += 1 }
                else { try check(try await storage.snapshot()?.rejection == .explicitServerRejection, "known rejection retained distinctly"); checks += 1 }
            }
            let (switched, switchedJournal, switchedPort, _) = try fixture(); await switchedPort.switchOnRead(2)
            try await fails(.contextChanged) { _ = try await switched.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
            try check(await switchedPort.statistics() == [0, 0, 0, 0], "context switch after prepare prevents port admission"); checks += 1
            try check(try await switchedJournal.snapshot()?.rejection == .preDispatchValidation, "prepared intent retained across account switch"); checks += 1
            try await fails(.contextChanged) { _ = try await switched.pendingState() }; checks += 1

            for mode in [MockPort.Receipt.missing, .negative, .malformed, .failure, .contextSwitch] {
                let (subject, storage, adapter, _) = try fixture()
                _ = try await subject.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
                let old = try await subject.observeReceipt(); await adapter.set(receipt: mode)
                try await fails { _ = try await subject.observeReceipt() }; checks += 1
                try await fails { _ = try await subject.acknowledge(old) }; checks += 1
                try check(try await storage.snapshot()?.phase == .unknown, "failed/newer lookup cannot release earlier positive receipt"); checks += 1
            }
            for mode in [MockPort.Career.wrongCareer, .booleanVersion, .missingState, .failure, .contextSwitch] {
                let (subject, storage, adapter, _) = try fixture()
                _ = try await subject.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
                _ = try await subject.acknowledge(subject.observeReceipt())
                await adapter.set(career: mode)
                try await fails { _ = try await subject.continueWithoutCharge() }; checks += 1
                try check(try await storage.snapshot()?.phase == .confirmed, "failed/invalid/stale free GET preserves confirmed continuation"); checks += 1
                try check((await adapter.statistics())[1] == 1, "continuation failure never dispatches another load"); checks += 1
            }
            let (logout, logoutJournal, logoutPort, _) = try fixture()
            _ = try await logout.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
            let stale = try await logout.observeReceipt(); await logoutPort.set(context: nil)
            try await logout.contextChanged()
            try await fails(.noVerifiedSession) { _ = try await logout.acknowledge(stale) }; checks += 1
            await logoutPort.set(context: try LoadSessionContext(scope: fixtureScope(), epoch: 6))
            try await fails(.contextChanged) { _ = try await logout.acknowledge(stale) }; checks += 1
            try check(try await logoutJournal.snapshot()?.phase == .unknown, "logout/relogin preserves domain uncertainty"); checks += 1
            let (restoredPrepared, preparedJournal, preparedPort, preparedDir) = try fixture()
            _ = restoredPrepared
            _ = try await preparedJournal.prepare(LoadIntent(scope: fixtureScope(), careerID: 7, idempotencyKey: originalKey))
            let reopened = try LoadFlow(journal: LoadJournal(directory: preparedDir, scope: fixtureScope()), port: preparedPort)
            try await fails { _ = try await reopened.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
            try check(await preparedPort.statistics() == [0, 0, 0, 0], "restored prepared state cannot recreate a dispatch permit"); checks += 1
            let (single, singleJournal, singlePort, _) = try fixture(); await singlePort.set(send: .held)
            let inFlight = Task { try await single.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }
            while (await singlePort.statistics())[1] == 0 { try await Task.sleep(for: .milliseconds(1)) }
            try await fails(.busy) { _ = try await single.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
            await singlePort.release(); _ = try await inFlight.value
            try check((await singlePort.statistics())[0] == 1, "one admission while command is pending"); checks += 1
            try check(try await singleJournal.snapshot()?.phase == .unknown, "held attempt remains domain unresolved"); checks += 1
            let (wrongPermit, _, wrongPort, _) = try fixture(); await wrongPort.set(send: .wrongPermit)
            try await fails(.permitMismatch) { _ = try await wrongPermit.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
            try check((await wrongPort.statistics())[1] == 0, "permit cannot authorize another career"); checks += 1
            for failAt in [1, 2] {
                let (blocked, _, blockedPort, blockedDir) = try fixture()
                await blockedPort.denyWrites(blockedDir, onContextRead: failAt)
                try await fails { _ = try await blocked.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
                try check(await blockedPort.statistics() == [0, 0, 0, 0], "failed prepare/dispatched persistence makes no session attempt"); checks += 1
                chmod(blockedDir.path, 0o700)
                let reopenedJournal = try LoadJournal(directory: blockedDir, scope: fixtureScope())
                let prior = try await reopenedJournal.snapshot()
                try check(failAt == 1 ? prior == nil : prior?.phase == .prepared, "failed persistence preserves only prior durable stage"); checks += 1
            }
            let (failedConsume, consumeJournal, consumePort, consumeDir) = try fixture()
            _ = try await failedConsume.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
            _ = try await failedConsume.acknowledge(failedConsume.observeReceipt())
            chmod(consumeDir.path, 0o500)
            try await fails { _ = try await failedConsume.continueWithoutCharge() }; checks += 1
            chmod(consumeDir.path, 0o700)
            let consumeRecovery = try LoadFlow(journal: LoadJournal(directory: consumeDir, scope: fixtureScope()), port: consumePort)
            _ = consumeJournal
            try check(try await consumeRecovery.pendingState()?.phase == .confirmed, "consume write failure keeps durable confirmed continuation"); checks += 1
            _ = try await consumeRecovery.continueWithoutCharge()
            try check((await consumePort.statistics())[1] == 1, "consume recovery uses only free GET, never another paid attempt"); checks += 1
            for mode in [MockPort.Send.wrongUUID, .wrongRevision, .wrongContext] {
                let (subject, storage, adapter, _) = try fixture(); await adapter.set(send: mode)
                try await fails(.permitMismatch) { _ = try await subject.attemptNewLoad(careerID: 7, idempotencyKey: originalKey) }; checks += 1
                try check((await adapter.statistics())[1] == 0, "permit rejects changed UUID/revision/session before simulated wire"); checks += 1
                try check(try await storage.snapshot()?.phase == .unknown, "invalid adapter permit attempt remains conservatively unresolved"); checks += 1
            }
            let (racing, _, racingPort, _) = try fixture()
            _ = try await racing.attemptNewLoad(careerID: 7, idempotencyKey: originalKey)
            _ = try await racing.acknowledge(racing.observeReceipt())
            _ = try await racing.continueWithoutCharge()
            await racingPort.set(career: .held)
            let delayedResume = Task { try await racing.continueWithoutCharge() }
            while (await racingPort.statistics())[3] < 2 { try await Task.sleep(for: .milliseconds(1)) }
            _ = try await racing.attemptNewLoad(careerID: 8, idempotencyKey: "00000000-0000-4000-8000-000000000002")
            await racingPort.releaseCareer()
            try await fails(.unresolved) { _ = try await delayedResume.value }; checks += 1
            try check((await racingPort.statistics())[1] == 2, "stale free resume adds no attempt beyond two explicit loads"); checks += 1
            print("PASS standalone load flow: \(checks) checks with real temporary journals and mock session port. No native broker, HTTP, UI or business-write enablement.")
        } catch { print("FAIL standalone load flow: \(error)"); exit(1) }
    }
}
