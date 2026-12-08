import Foundation

// Native-only port. The host exposes only bounded LOAD015 actions; general requests stay read-only.
public final class NativeCareerLoadPort: LoadSessionPort {
    private let broker: NativeSessionBroker
    private let journal: LoadJournal
    private let authorizeDispatch: (() throws -> Void)?
    public typealias FinalDispatch = (LoadIntent, Int, () throws -> Void) throws -> Void
    private let finalDispatch: FinalDispatch?
    public init(broker: NativeSessionBroker, journal: LoadJournal, authorizeDispatch: (() throws -> Void)? = nil, finalDispatch: FinalDispatch? = nil) {
        self.broker = broker; self.journal = journal; self.authorizeDispatch = authorizeDispatch; self.finalDispatch = finalDispatch
    }

    public func verifiedContext() async throws -> LoadSessionContext? {
        let status = await broker.status()
        guard let account = status.account, !status.uncertainAuthentication else { return nil }
        let configuration = await broker.configuration
        let scope = try JournalScope(applicationBase: configuration.applicationBase, accountID: account.id,
                                     allowDebugLoopbackHTTP: configuration.allowsInsecureLoopback)
        return try LoadSessionContext(scope: scope, epoch: status.epoch)
    }
    private func require(_ expected: LoadSessionContext, intent: LoadIntent) async throws {
        guard intent.scope == expected.scope, try await verifiedContext() == expected else { throw LoadFlowFailure.contextChanged }
    }
    private func target(_ intent: LoadIntent, expected: LoadSessionContext) throws -> NativeLoadTarget {
        try NativeLoadTarget(careerID: intent.careerID, idempotencyKey: intent.idempotencyKey,
                             accountID: expected.scope.accountID, epoch: expected.epoch)
    }
    public func dispatchLoad(_ intent: LoadIntent, permit: LoadDispatchPermit) async throws -> LoadDispatchOutcome {
        var enteredBroker = false
        do {
            guard intent == permit.intent else { throw LoadPortFailure.beforeDispatch }
            try await require(permit.context, intent: intent)
            let target = try target(intent, expected: permit.context)
            enteredBroker = true
            let result = try await broker.performNativeLoad(target) { [self] in
                // No cached revision: admission is held by the broker while we read the real durable file.
                guard let current = try await verifiedContext(), current == permit.context else { throw LoadPortFailure.beforeDispatch }
                guard let record = try await journal.snapshot(), record.phase == .dispatched,
                      record.intent == intent, record.revision == permit.journalRevision else { throw LoadPortFailure.beforeDispatch }
                let consume = {
                    try self.authorizeDispatch?()
                    try permit.consume(intent: intent, current: current, revision: record.revision)
                }
                if let finalDispatch { try finalDispatch(intent, record.revision, consume) }
                else { try consume() }
            }
            try await require(permit.context, intent: intent)
            switch result {
            case .responseReceived: return .responseReceived
            case .explicitRejection: return .explicitRejection
            }
        } catch NativeLoadFailure.beforeDispatch { throw LoadPortFailure.beforeDispatch }
        catch { throw enteredBroker ? LoadPortFailure.uncertain : LoadPortFailure.beforeDispatch }
    }
    public func lookupReceipt(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data? {
        try await require(expected, intent: intent)
        let reply = try await broker.readNativeLoadReceipt(target(intent, expected: expected))
        try await require(expected, intent: intent)
        guard reply.status == 200, reply.epoch == expected.epoch,
              let envelope = try JSONSerialization.jsonObject(with: reply.body) as? [String: Any],
              let data = envelope["data"] as? [String: Any] else { throw SessionFailure.unreadableResponse }
        // LoadFlow/journal validate all nine exact receipt fields and bind the latest observation.
        return try JSONSerialization.data(withJSONObject: data, options: [.sortedKeys])
    }
    public func readSavedCareer(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data {
        try await require(expected, intent: intent)
        let reply = try await broker.perform(.read(path: "/careers/\(intent.careerID)", accountID: expected.scope.accountID, epoch: expected.epoch))
        try await require(expected, intent: intent)
        guard reply.status == 200, reply.epoch == expected.epoch else { throw SessionFailure.unreadableResponse }
        return reply.body
    }
}
