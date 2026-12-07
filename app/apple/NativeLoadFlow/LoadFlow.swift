import Foundation
import CoreFoundation

public enum LoadFlowFailure: String, Error { case busy, noVerifiedSession, contextChanged, invalidPortReply, unresolved, invalidCareerRead, permitUsed, permitMismatch }
public enum LoadPortFailure: Error { case beforeDispatch, uncertain }
public struct LoadSessionContext: Equatable {
    public let scope: JournalScope
    public let epoch: Int
    public init(scope: JournalScope, epoch: Int) throws {
        guard epoch >= 0, epoch <= 9_007_199_254_740_991 else { throw LoadFlowFailure.noVerifiedSession }
        self.scope = scope; self.epoch = epoch
    }
}
public enum LoadDispatchOutcome { case responseReceived, explicitRejection }

// Native ports consume the permit at their last predispatch point.
// NativeCareerLoadPort supplies the private broker adapter; this core remains port-driven.
public protocol LoadSessionPort {
    func verifiedContext() async throws -> LoadSessionContext?
    func dispatchLoad(_ intent: LoadIntent, permit: LoadDispatchPermit) async throws -> LoadDispatchOutcome
    func lookupReceipt(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data?
    func readSavedCareer(_ intent: LoadIntent, expected: LoadSessionContext) async throws -> Data
}
public final class LoadDispatchPermit {
    public let intent: LoadIntent
    public let context: LoadSessionContext
    public let journalRevision: Int
    private let lock = NSLock()
    private var used = false
    fileprivate init(intent: LoadIntent, context: LoadSessionContext, revision: Int) { self.intent = intent; self.context = context; journalRevision = revision }
    public func consume(intent: LoadIntent, current: LoadSessionContext, revision: Int) throws {
        lock.lock(); defer { lock.unlock() }
        guard self.intent == intent, context == current, journalRevision == revision else { throw LoadFlowFailure.permitMismatch }
        guard !used else { throw LoadFlowFailure.permitUsed }
        used = true
    }
    fileprivate var wasConsumed: Bool { lock.lock(); defer { lock.unlock() }; return used }
}
public struct LoadAcknowledgement {
    fileprivate let token: ReceiptObservation
    fileprivate let context: LoadSessionContext
}
public struct FreeCareerContinuation {
    public let careerID: Int
    public let version: Int
    // Transient response only; never enters the journal or diagnostics.
    public let responseData: Data
}

public actor LoadFlow {
    private let journal: LoadJournal
    private let port: LoadSessionPort
    private var attempting = false
    public init(journal: LoadJournal, port: LoadSessionPort) { self.journal = journal; self.port = port }
    private func verified(_ expected: LoadSessionContext? = nil) async throws -> LoadSessionContext {
        guard let current = try await port.verifiedContext() else { throw LoadFlowFailure.noVerifiedSession }
        let journalScope = await journal.scope
        guard current.scope == journalScope else { throw LoadFlowFailure.contextChanged }
        if let expected, current != expected { throw LoadFlowFailure.contextChanged }
        return current
    }
    public func pendingState() async throws -> LoadJournalRecord? {
        let context = try await verified()
        let result = try await journal.snapshot()
        _ = try await verified(context)
        return result
    }
    @discardableResult
    public func attemptNewLoad(careerID: Int, idempotencyKey: String) async throws -> LoadJournalRecord {
        guard !attempting else { throw LoadFlowFailure.busy }
        attempting = true; defer { attempting = false }
        let context = try await verified()
        let intent = try LoadIntent(scope: context.scope, careerID: careerID, idempotencyKey: idempotencyKey)
        let prepared = try await journal.prepare(intent)
        do { _ = try await verified(context) }
        catch {
            _ = try await journal.recordRejection(revision: prepared.revision, reason: .preDispatchValidation)
            throw error
        }
        let dispatched = try await journal.markDispatched(revision: prepared.revision)
        let permit = LoadDispatchPermit(intent: intent, context: context, revision: dispatched.revision)
        let outcome: LoadDispatchOutcome
        do {
            outcome = try await port.dispatchLoad(intent, permit: permit)
        } catch {
            if case LoadPortFailure.beforeDispatch = error, !permit.wasConsumed {
                _ = try await journal.recordRejection(revision: dispatched.revision, reason: .preDispatchValidation)
            } else { _ = try await journal.markUnknown(revision: dispatched.revision) }
            throw error
        }
        guard permit.wasConsumed else {
            _ = try await journal.markUnknown(revision: dispatched.revision)
            throw LoadFlowFailure.invalidPortReply
        }
        do { _ = try await verified(context) }
        catch { _ = try await journal.markUnknown(revision: dispatched.revision); throw error }
        switch outcome {
        case .responseReceived:
            // Even a received POST200 is not the latest operation receipt or user acknowledgement.
            return try await journal.markUnknown(revision: dispatched.revision)
        case .explicitRejection:
            return try await journal.recordRejection(revision: dispatched.revision, reason: .explicitServerRejection)
        }
    }
    public func observeReceipt() async throws -> LoadAcknowledgement {
        guard !attempting else { throw LoadFlowFailure.busy }
        let context = try await verified()
        guard let record = try await journal.snapshot(), record.requiresReconciliation else { throw LoadFlowFailure.unresolved }
        let token = try await journal.beginObservation(revision: record.revision)
        do {
            _ = try await verified(context)
            let data = try await port.lookupReceipt(record.intent, expected: context)
            _ = try await verified(context)
            try await journal.observe(token, sourceScope: context.scope, receiptData: data)
            return LoadAcknowledgement(token: token, context: context)
        } catch {
            // A late older failure cannot invalidate a newer candidate; the journal checks token generation first.
            try? await journal.observe(token, sourceScope: context.scope, receiptData: nil)
            throw error
        }
    }
    @discardableResult
    public func acknowledge(_ candidate: LoadAcknowledgement, authorize: (() throws -> Void)? = nil) async throws -> LoadJournalRecord {
        _ = try await verified(candidate.context)
        let confirmed = try await journal.acknowledge(candidate.token, currentScope: candidate.context.scope, authorize: authorize)
        _ = try await verified(candidate.context)
        return confirmed
    }
    public func contextChanged() async throws {
        if let record = try await journal.snapshot(), record.requiresReconciliation {
            try await journal.invalidateObservation(revision: record.revision)
        }
    }
    public func continueWithoutCharge() async throws -> FreeCareerContinuation {
        let context = try await verified()
        guard let record = try await journal.snapshot(), [.confirmed, .consumed].contains(record.phase) else { throw LoadFlowFailure.unresolved }
        let body = try await port.readSavedCareer(record.intent, expected: context)
        _ = try await verified(context)
        let continuation = try decodeCareer(body, expectedCareer: record.intent.careerID)
        if record.phase == .confirmed { _ = try await journal.consumeContinuation(revision: record.revision) }
        _ = try await verified(context)
        // A consumed resume may overlap another deliberate load while its free GET awaits.
        // Recheck the durable record before returning any prior-career body.
        guard let latest = try await journal.snapshot(), latest.intent == record.intent, latest.phase == .consumed,
              latest.revision == (record.phase == .confirmed ? record.revision + 1 : record.revision) else { throw LoadFlowFailure.unresolved }
        return continuation
    }
    private func decodeCareer(_ data: Data, expectedCareer: Int) throws -> FreeCareerContinuation {
        guard data.count <= 8 * 1024 * 1024, let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = envelope["data"] as? [String: Any], let career = payload["career"] as? [String: Any],
              integer(career["id"]) == expectedCareer, let version = integer(career["version"]), version > 0,
              payload["state"] is [String: Any] else { throw LoadFlowFailure.invalidCareerRead }
        return FreeCareerContinuation(careerID: expectedCareer, version: version, responseData: data)
    }
    private func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
              number.doubleValue >= 1, number.doubleValue <= 9_007_199_254_740_991,
              number.doubleValue.rounded() == number.doubleValue else { return nil }; return number.intValue
    }
}
