import Foundation
import Security

public actor NativeCareerLoadController {
    private final class Session {
        let journal: LoadJournal
        let flow: LoadFlow
        let authority: NativeLoadDispatchAuthority
        let admission: NativeCommandAdmission
        init(broker: NativeSessionBroker, directory: URL, scope: JournalScope) throws {
            let admission = try NativeCommandAdmission(directory: directory, scope: scope)
            let journal = try LoadJournal(directory: directory, scope: scope, admission: admission)
            let authority = NativeLoadDispatchAuthority()
            self.journal = journal; self.authority = authority; self.admission = admission
            let port = NativeCareerLoadPort(broker: broker, journal: journal, authorizeDispatch: { try authority.validate() },
                                           finalDispatch: { try admission.authorizeLoadDispatch(intent: $0, revision: $1, consume: $2) })
            flow = LoadFlow(journal: journal, port: port)
        }
    }
    private struct Candidate {
        let acknowledgement: LoadAcknowledgement
        let context: LoadSessionContext
        let viewID: String
        let scopeKey: String
        let revision: Int
        let generation: Int
        let digest: String
        let confirmation: String
        let fence: NativeLoadFence
        let sequence: UUID
    }
    // Created only from the direct successful dispatch return, never from a recovered snapshot.
    private final class PositiveLoadAction {
        let record: LoadJournalRecord
        let context: LoadSessionContext
        let viewID: String
        let fence: NativeLoadFence
        private let lock = NSLock()
        private var used = false
        init(record: LoadJournalRecord, context: LoadSessionContext, viewID: String, fence: NativeLoadFence) {
            self.record = record; self.context = context; self.viewID = viewID; self.fence = fence
        }
        func consume(observed: LoadJournalRecord, context: LoadSessionContext, access: NativeLoadAccess) throws {
            lock.lock(); defer { lock.unlock() }
            guard !used, !Task.isCancelled, self.context == context, viewID == access.viewID,
                  observed.intent == record.intent, observed.revision == record.revision, observed.phase == .unknown else { throw CareerLoadBridgeFailure.staleConfirmation }
            try fence.requireValid(); try access.requireValid()
            used = true
        }
    }
    private let broker: NativeSessionBroker
    private let directory: URL
    private let operationID: () throws -> String
    private var sessions: [String: Session] = [:]
    private var busy = false
    private var currentSession: Session?
    private var candidate: Candidate?
    private var acknowledgingFence: NativeLoadFence?
    private var normalActionFence: NativeLoadFence?
    private var latestCheck = UUID()
    public init(broker: NativeSessionBroker, directory: URL, operationID: @escaping () throws -> String = NativeSecureRandom.operationID) {
        self.broker = broker; self.directory = directory; self.operationID = operationID
    }
    private func clearCandidate() {
        candidate?.fence.invalidate(); candidate = nil
        acknowledgingFence?.invalidate(); normalActionFence?.invalidate()
        latestCheck = UUID()
    }
    public func invalidateConfirmation() async {
        clearCandidate()
    }
    private func context(_ request: CareerLoadBridgeRequest, access: NativeLoadAccess) async throws -> LoadSessionContext {
        try access.requireValid()
        guard request.accountID == access.accountID, request.epoch == access.epoch else { throw CareerLoadBridgeFailure.contextChanged }
        let configuration = await broker.configuration
        let status = await broker.status()
        try access.requireValid()
        guard status.account?.id == request.accountID, status.epoch == request.epoch, !status.uncertainAuthentication else { throw CareerLoadBridgeFailure.contextChanged }
        let scope = try JournalScope(applicationBase: configuration.applicationBase, accountID: request.accountID, allowDebugLoopbackHTTP: configuration.allowsInsecureLoopback)
        return try LoadSessionContext(scope: scope, epoch: status.epoch)
    }
    private func session(_ context: LoadSessionContext) throws -> Session {
        if let saved = sessions[context.scope.storageKey] { return saved }
        let created = try Session(broker: broker, directory: directory, scope: context.scope)
        sessions[context.scope.storageKey] = created
        return created
    }
    private func checked(_ request: CareerLoadBridgeRequest, access: NativeLoadAccess, expected: LoadSessionContext) async throws {
        guard try await context(request, access: access) == expected else { throw CareerLoadBridgeFailure.contextChanged }
    }
    public func perform(_ request: CareerLoadBridgeRequest, access: NativeLoadAccess) async throws -> CareerLoadBridgeReply {
        let expected = try await context(request, access: access)
        let sequence: UUID?
        if request.action == .check { clearCandidate(); let value = UUID(); latestCheck = value; sequence = value } else { sequence = nil }
        guard !busy else {
            throw CareerLoadBridgeFailure.busy
        }
        busy = true
        defer { busy = false; currentSession?.authority.install(nil); acknowledgingFence = nil; normalActionFence?.invalidate(); normalActionFence = nil }
        let selected: Session
        do { selected = try session(expected) }
        catch { try access.requireValid(); return unavailable(request) }
        currentSession = selected
        selected.authority.install(access)
        if let old = candidate, old.context != expected || old.viewID != access.viewID || old.scopeKey != expected.scope.storageKey {
            clearCandidate()
        }
        do {
            let reply: CareerLoadBridgeReply
            switch request.action {
            case .status:
                reply = try await snapshotReply(request, session: selected)
            case .begin:
                guard let careerID = request.careerID else { throw CareerLoadBridgeFailure.forbidden }
                let existing = try await selected.flow.pendingState()
                guard existing?.blocksNewIntent != true else { throw CareerLoadBridgeFailure.unresolved }
                clearCandidate()
                let actionFence = NativeLoadFence(); normalActionFence = actionFence
                let actionGeneration = latestCheck
                try await ownership(careerID: careerID, request: request, access: access, expected: expected)
                // Mint once only after ownership/current-context validation; never recover with another POST.
                let key = try operationID()
                guard key != existing?.intent.idempotencyKey else { throw CareerLoadBridgeFailure.unavailable }
                let originalIntent = try LoadIntent(scope: expected.scope, careerID: careerID, idempotencyKey: key)
                var positive: LoadJournalRecord?
                do {
                    let direct = try await selected.flow.attemptNewLoad(careerID: careerID, idempotencyKey: key)
                    if direct.phase == .unknown { positive = direct }
                }
                catch {
                    try await checked(request, access: access, expected: expected)
                    guard let saved = try await selected.flow.pendingState(), saved.intent.careerID == careerID, saved.intent.idempotencyKey == key else { throw CareerLoadBridgeFailure.unavailable }
                }
                if let positive {
                    guard positive.intent == originalIntent, positive.revision > (existing?.revision ?? 0) else { throw CareerLoadBridgeFailure.unavailable }
                    let action = PositiveLoadAction(record: positive, context: expected, viewID: access.viewID, fence: actionFence)
                    do { try await completePositiveLoad(action, request: request, access: access, session: selected, generation: actionGeneration) }
                    catch { actionFence.invalidate() } // Keep durable unknown/confirmed; recovery never borrows this action.
                }
                reply = try await snapshotReply(request, session: selected)
            case .check:
                guard let record = try await selected.flow.pendingState(), record.intent.careerID == request.careerID,
                      record.requiresReconciliation, let sequence else { throw CareerLoadBridgeFailure.unresolved }
                do {
                    let acknowledgement = try await selected.flow.observeReceipt()
                    try await checked(request, access: access, expected: expected)
                    guard sequence == latestCheck, let latest = try await selected.flow.pendingState() else { throw CareerLoadBridgeFailure.staleConfirmation }
                    // Prepared/rejected stay blocked under this UI packet, even if a lookup returns a receipt.
                    if ![.unknown, .dispatched].contains(latest.phase) {
                        reply = try await snapshotReply(request, session: selected)
                    } else {
                        let token = try Self.confirmationID()
                        candidate = Candidate(acknowledgement: acknowledgement, context: expected, viewID: access.viewID,
                                              scopeKey: expected.scope.storageKey, revision: latest.revision, generation: latest.observationGeneration,
                                              digest: latest.intent.digest, confirmation: token, fence: NativeLoadFence(), sequence: sequence)
                        reply = self.reply(request, record: latest, confirmation: token)
                    }
                } catch {
                    clearCandidate()
                    try await checked(request, access: access, expected: expected)
                    reply = try await snapshotReply(request, session: selected)
                }
            case .confirm:
                guard let stored = candidate, stored.confirmation == request.confirmationID, stored.viewID == access.viewID,
                      stored.context == expected, stored.scopeKey == expected.scope.storageKey, stored.sequence == latestCheck,
                      let record = try await selected.flow.pendingState(), record.intent.careerID == request.careerID,
                      record.revision == stored.revision, record.observationGeneration == stored.generation,
                      record.intent.digest == stored.digest else { throw CareerLoadBridgeFailure.staleConfirmation }
                try stored.fence.requireValid(); try access.requireValid()
                candidate = nil; acknowledgingFence = stored.fence
                try await broker.acknowledgeNativeLoad(accountID: request.accountID, expectedEpoch: request.epoch) {
                    _ = try await selected.flow.acknowledge(stored.acknowledgement) {
                        try selected.admission.validateNewLoad()
                        guard !Task.isCancelled else { throw CareerLoadBridgeFailure.contextChanged }
                        try access.requireValid(); try stored.fence.requireValid()
                    }
                }
                reply = try await snapshotReply(request, session: selected)
            case .resume:
                guard let record = try await selected.flow.pendingState(), record.intent.careerID == request.careerID,
                      [.confirmed, .consumed].contains(record.phase) else { throw CareerLoadBridgeFailure.unresolved }
                let continuation: FreeCareerContinuation
                do { continuation = try await selected.flow.continueWithoutCharge() }
                catch { throw CareerLoadBridgeFailure.freeReadUnavailable }
                guard let latest = try await selected.flow.pendingState(), latest.intent == record.intent, latest.phase == .consumed,
                      latest.revision == (record.phase == .confirmed ? record.revision + 1 : record.revision) else { throw CareerLoadBridgeFailure.unresolved }
                reply = self.reply(request, record: latest, career: .init(id: continuation.careerID, version: continuation.version))
            }
            try await checked(request, access: access, expected: expected)
            return reply
        } catch {
            if [.check, .confirm].contains(request.action) { clearCandidate() }
            if error is JournalFailure { try await checked(request, access: access, expected: expected); return unavailable(request) }
            if let safe = error as? CareerLoadBridgeFailure { throw safe }
            throw CareerLoadBridgeFailure.unavailable
        }
    }
    private func completePositiveLoad(_ action: PositiveLoadAction, request: CareerLoadBridgeRequest, access: NativeLoadAccess, session: Session, generation: UUID) async throws {
        try action.fence.requireValid()
        try await checked(request, access: access, expected: action.context)
        guard generation == latestCheck, action.record.intent.careerID == request.careerID else { throw CareerLoadBridgeFailure.staleConfirmation }
        let acknowledgement = try await session.flow.observeReceipt()
        try await checked(request, access: access, expected: action.context)
        guard generation == latestCheck, let observed = try await session.flow.pendingState(),
              observed.intent == action.record.intent, observed.revision == action.record.revision, observed.phase == .unknown else { throw CareerLoadBridgeFailure.staleConfirmation }
        try await broker.acknowledgeNativeLoad(accountID: request.accountID, expectedEpoch: request.epoch) {
            _ = try await session.flow.acknowledge(acknowledgement) {
                try session.admission.validateNewLoad()
                try action.consume(observed: observed, context: action.context, access: access)
            }
        }
        try await checked(request, access: access, expected: action.context)
    }
    private func ownership(careerID: Int, request: CareerLoadBridgeRequest, access: NativeLoadAccess, expected: LoadSessionContext) async throws {
        let result = try await broker.perform(.read(path: "/careers/\(careerID)", accountID: request.accountID, epoch: request.epoch))
        try await checked(request, access: access, expected: expected)
        guard result.status == 200, result.epoch == expected.epoch,
              let envelope = try? JSONSerialization.jsonObject(with: result.body) as? [String: Any],
              let data = envelope["data"] as? [String: Any], let career = data["career"] as? [String: Any],
              CareerLoadBridgeRequest.integer(career["id"]) == careerID,
              let version = CareerLoadBridgeRequest.integer(career["version"]), version > 0,
              data["state"] is [String: Any] else { throw CareerLoadBridgeFailure.ownership }
    }
    private func snapshotReply(_ request: CareerLoadBridgeRequest, session: Session) async throws -> CareerLoadBridgeReply {
        let record = try await session.flow.pendingState()
        if let stored = candidate, record?.revision != stored.revision || record?.observationGeneration != stored.generation || record?.intent.digest != stored.digest { clearCandidate() }
        return reply(request, record: record)
    }
    private func reply(_ request: CareerLoadBridgeRequest, record: LoadJournalRecord?, confirmation: String? = nil, career: CareerLoadBridgeReply.Career? = nil) -> CareerLoadBridgeReply {
        let pending = record?.requiresReconciliation == true
        let resumable = record.map { [.confirmed, .consumed].contains($0.phase) } ?? false
        let reason: String? = record?.phase == .rejected ? "This load was rejected. Its saved outcome still needs checking." : (pending ? "Check the saved load before continuing." : nil)
        return CareerLoadBridgeReply(accountID: request.accountID, epoch: request.epoch, careerID: record?.intent.careerID,
                                     phase: record?.phase.rawValue ?? "empty", reason: reason, canCheckReceipt: pending,
                                     canContinue: confirmation != nil, canResume: resumable, confirmationID: confirmation, career: career)
    }
    private func unavailable(_ request: CareerLoadBridgeRequest) -> CareerLoadBridgeReply {
        CareerLoadBridgeReply(accountID: request.accountID, epoch: request.epoch, careerID: request.careerID, phase: "unavailable",
                              reason: "Saved-load recovery is unavailable. Do not start another load.", canCheckReceipt: false, canContinue: false, canResume: false, confirmationID: nil, career: nil)
    }
    private static func confirmationID() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard bytes.withUnsafeMutableBytes({ SecRandomCopyBytes(kSecRandomDefault, $0.count, $0.baseAddress!) }) == errSecSuccess else { throw CareerLoadBridgeFailure.unavailable }
        return Data(bytes).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}
