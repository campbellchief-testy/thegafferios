import Foundation

private final class OfferReviewDispatchPermit {
    private let lock=NSLock();private var used=false
    func consume()throws { lock.lock();defer { lock.unlock() };guard !used else { throw CareerOfferReviewFailure.contextChanged };used=true }
}
final class NativeOfferReviewPort {
    let broker:NativeSessionBroker
    let admission:NativeCommandAdmission
    private let reads:NativeFirstFriendlyPort
    init(broker:NativeSessionBroker,admission:NativeCommandAdmission) { self.broker=broker;self.admission=admission;reads=NativeFirstFriendlyPort(broker:broker,admission:admission) }
    func context(access:NativeLoadAccess)async throws->LoadSessionContext { try await reads.context(access:access) }
    func require(_ context:LoadSessionContext,access:NativeLoadAccess)async throws { try await reads.require(context,access:access) }
    private func projection(_ path:String,context:LoadSessionContext,access:NativeLoadAccess)async throws->[String:Any] {
        try await require(context,access:access)
        let reply=try await broker.perform(.read(path:path,accountID:context.scope.accountID,epoch:context.epoch));try await require(context,access:access)
        guard reply.status==200,reply.epoch==context.epoch,let data=try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw CareerOfferReviewFailure.unavailable };return data
    }
    func version(careerID:Int,context:LoadSessionContext,access:NativeLoadAccess)async throws->Int { try await reads.careerVersion(careerID:careerID,context:context,access:access) }
    func batch(careerID:Int,context:LoadSessionContext,access:NativeLoadAccess)async throws->(NativeOfferReviewBatch,NativeOfferReviewFinancialContext) {
        let original=try admission.reviewFinancialContext(careerID:careerID)
        let saved=try await projection("/careers/\(careerID)",context:context,access:access)
        let economy=try await projection("/careers/\(careerID)/economy",context:context,access:access)
        let batch=try NativeOfferReviewBatch(saved:saved,economy:economy,careerID:careerID)
        guard batch.version==original.version,try await version(careerID:careerID,context:context,access:access)==batch.version,
              try admission.reviewFinancialContext(careerID:careerID)==original else { throw CareerOfferReviewFailure.versionChanged }
        return (batch,original)
    }
    func requireReviewed(_ intent:OfferReviewIntent,context:LoadSessionContext,access:NativeLoadAccess)async throws {
        let saved=try await projection("/careers/\(intent.careerID)",context:context,access:access)
        let economy=try await projection("/careers/\(intent.careerID)/economy",context:context,access:access)
        let batch=try NativeOfferReviewBatch(saved:saved,economy:economy,careerID:intent.careerID,reviewedIntent:intent)
        guard batch.version==intent.expectedVersion+1,try await version(careerID:intent.careerID,context:context,access:access)==batch.version else { throw CareerOfferReviewFailure.versionChanged }
    }
    private func target(_ intent:OfferReviewIntent,context:LoadSessionContext)throws->NativeOfferReviewTarget {
        guard intent.scope==context.scope else { throw CareerOfferReviewFailure.contextChanged }
        return try NativeOfferReviewTarget(careerID:intent.careerID,sourceMatchOperationID:intent.sourceMatchOperationID,weeklyOperationID:intent.weeklyOperationID,operationID:intent.operationID,accountID:context.scope.accountID,epoch:context.epoch)
    }
    private func decoded(_ reply:BrokerReply,intent:OfferReviewIntent,context:LoadSessionContext)throws->OfferReviewReceipt {
        guard reply.status==200,reply.epoch==context.epoch,reply.body.count<=512*1024,let data=try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw CareerOfferReviewFailure.unavailable }
        return try OfferReviewReceipt(data:JSONSerialization.data(withJSONObject:data,options:[.sortedKeys]),matching:intent)
    }
    func dispatch(_ created:OfferReviewJournalSnapshot,context:LoadSessionContext,access:NativeLoadAccess)async throws->OfferReviewReceipt {
        guard !created.acknowledged else { throw CareerOfferReviewFailure.unresolved };try await require(context,access:access)
        let intent=created.intent,permit=OfferReviewDispatchPermit()
        let reply=try await broker.performNativeOfferReview(target(intent,context:context),submission:intent.submissionJSON) { [self] in
            try admission.authorizeOfferReviewDispatch(intent:intent,revision:created.revision) { try Task.checkCancellation();try access.requireValid();try permit.consume() }
        }
        try await require(context,access:access);let receipt=try decoded(reply,intent:intent,context:context)
        guard receipt.completed else { throw CareerOfferReviewFailure.unresolved };return receipt
    }
    func receipt(_ intent:OfferReviewIntent,context:LoadSessionContext,access:NativeLoadAccess)async throws->OfferReviewReceipt {
        try await require(context,access:access);let reply=try await broker.readNativeOfferReviewReceipt(target(intent,context:context));try await require(context,access:access)
        return try decoded(reply,intent:intent,context:context)
    }
}
