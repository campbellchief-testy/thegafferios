import Foundation

private final class WeeklyDispatchPermit {
    private let lock = NSLock();private var used = false
    func consume() throws { lock.lock();defer {lock.unlock()};guard !used else {throw CareerWeeklyFailure.contextChanged};used = true }
}
final class NativeWeeklyPort {
    let broker: NativeSessionBroker
    let admission: NativeCommandAdmission
    private let reads: NativeFirstFriendlyPort
    init(broker:NativeSessionBroker,admission:NativeCommandAdmission) { self.broker = broker;self.admission = admission;reads = NativeFirstFriendlyPort(broker:broker,admission:admission) }
    func context(access:NativeLoadAccess) async throws -> LoadSessionContext { try await reads.context(access:access) }
    func require(_ expected:LoadSessionContext,access:NativeLoadAccess) async throws { try await reads.require(expected,access:access) }
    func careerVersion(careerID:Int,context:LoadSessionContext,access:NativeLoadAccess) async throws -> Int {
        try await reads.careerVersion(careerID:careerID,context:context,access:access)
    }
    private func target(_ intent:WeeklyIntent,context:LoadSessionContext) throws -> NativeWeeklyTarget {
        guard intent.scope == context.scope else { throw CareerWeeklyFailure.contextChanged }
        return try NativeWeeklyTarget(careerID:intent.careerID,sourceMatchOperationID:intent.sourceMatchOperationID,
            operationID:intent.operationID,accountID:context.scope.accountID,epoch:context.epoch)
    }
    private func decoded(_ reply:BrokerReply,intent:WeeklyIntent,context:LoadSessionContext) throws -> WeeklyReceipt {
        guard reply.status == 200,reply.epoch == context.epoch,reply.body.count <= 16 * 1024 * 1024,
              let o = try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw CareerWeeklyFailure.unavailable }
        return try WeeklyReceipt(data:JSONSerialization.data(withJSONObject:o,options:[.sortedKeys]),matching:intent)
    }
    func dispatch(_ created:WeeklyJournalSnapshot,context:LoadSessionContext,access:NativeLoadAccess) async throws -> WeeklyReceipt {
        guard !created.acknowledged else { throw CareerWeeklyFailure.unresolved };try await require(context,access:access)
        let intent = created.intent;let permit = WeeklyDispatchPermit()
        let reply = try await broker.performNativeWeekly(target(intent,context:context),submission:intent.submissionJSON) { [self] in
            try admission.authorizeWeeklyDispatch(intent:intent,revision:created.revision) {
                try Task.checkCancellation();try access.requireValid();try permit.consume()
            }
        }
        try await require(context,access:access)
        let receipt = try decoded(reply,intent:intent,context:context)
        guard receipt.completed else { throw CareerWeeklyFailure.unresolved };return receipt
    }
    func receipt(_ intent:WeeklyIntent,context:LoadSessionContext,access:NativeLoadAccess) async throws -> WeeklyReceipt {
        try await require(context,access:access)
        let reply = try await broker.readNativeWeeklyReceipt(target(intent,context:context))
        try await require(context,access:access);return try decoded(reply,intent:intent,context:context)
    }
}
