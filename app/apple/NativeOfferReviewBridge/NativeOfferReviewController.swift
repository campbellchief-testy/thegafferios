import Foundation
import Security

public actor NativeOfferReviewController {
    private final class Session {
        let admission:NativeCommandAdmission
        let port:NativeOfferReviewPort
        init(broker:NativeSessionBroker,directory:URL,scope:JournalScope)throws { admission=try NativeCommandAdmission(directory:directory,scope:scope);port=NativeOfferReviewPort(broker:broker,admission:admission) }
    }
    private struct Candidate {
        let observation:OfferReviewObservation
        let context:LoadSessionContext
        let viewID:String
        let token:String
        let fence:NativeLoadFence
        let intent:OfferReviewIntent
    }
    private let broker:NativeSessionBroker
    private let directory:URL
    private let operationID:()throws->String
    private var sessions:[String:Session]=[:]
    private var busy=false
    private var candidate:Candidate?
    private var activeFence:NativeLoadFence?
    private var generation=UUID()
    public init(broker:NativeSessionBroker,directory:URL,operationID:@escaping ()throws->String=NativeSecureRandom.operationID) { self.broker=broker;self.directory=directory;self.operationID=operationID }
    public func invalidateConfirmation() { candidate?.fence.invalidate();candidate=nil;activeFence?.invalidate();generation=UUID() }
    private func session(_ request:CareerOfferReviewBridgeRequest,access:NativeLoadAccess)async throws->(Session,LoadSessionContext) {
        try access.requireValid();guard request.accountID==access.accountID,request.epoch==access.epoch else { throw CareerOfferReviewFailure.contextChanged }
        let c=await broker.configuration,scope=try JournalScope(applicationBase:c.applicationBase,accountID:request.accountID,allowDebugLoopbackHTTP:c.allowsInsecureLoopback)
        let selected:Session
        if let old=sessions[scope.storageKey] { selected=old } else { selected=try Session(broker:broker,directory:directory,scope:scope);sessions[scope.storageKey]=selected }
        return (selected,try await selected.port.context(access:access))
    }
    private func intent(_ request:CareerOfferReviewBridgeRequest,scope:JournalScope,batch:NativeOfferReviewBatch,financial:NativeOfferReviewFinancialContext,operationID:String)throws->OfferReviewIntent {
        guard request.expectedVersion==batch.version,batch.version==financial.version else { throw CareerOfferReviewFailure.versionChanged }
        let body:[String:Any]=["operation_id":operationID,"expected_version":batch.version,"source_match_operation_id":financial.sourceMatchOperationID,"weekly_operation_id":financial.weeklyOperationID,"offer_keys":batch.keys]
        return try OfferReviewIntent(scope:scope,careerID:request.careerID,inputJSON:JSONSerialization.data(withJSONObject:body,options:[.sortedKeys]),witnessJSON:batch.witnessJSON)
    }
    public func perform(_ request:CareerOfferReviewBridgeRequest,access:NativeLoadAccess)async throws->CareerOfferReviewBridgeReply {
        let (selected,expected)=try await session(request,access:access);if request.action == .check { invalidateConfirmation() }
        guard !busy else { throw CareerOfferReviewFailure.busy };busy=true;defer { busy=false;activeFence?.invalidate();activeFence=nil }
        if let old=candidate,old.context != expected || old.viewID != access.viewID { invalidateConfirmation() }
        do {
            let reply:CareerOfferReviewBridgeReply
            switch request.action {
            case .status:reply=try await status(request,selected:selected,expected:expected,access:access)
            case .begin:
                invalidateConfirmation();let fence=NativeLoadFence();activeFence=fence;let ticket=generation
                let prior=try selected.admission.offerReviewSnapshot();guard prior?.acknowledged != false else { throw CareerOfferReviewFailure.unresolved }
                try selected.admission.requireOfferReviewStageAvailable()
                let (batch,financial)=try await selected.port.batch(careerID:request.careerID,context:expected,access:access)
                _=try intent(request,scope:expected.scope,batch:batch,financial:financial,operationID:"00000000-0000-0000-0000-000000000000")
                let originalIntent=try intent(request,scope:expected.scope,batch:batch,financial:financial,operationID:operationID())
                guard originalIntent.operationID != prior?.intent.operationID else { throw CareerOfferReviewFailure.unavailable }
                let created=try selected.admission.beginOfferReview(originalIntent)
                do {
                    let original=try await selected.port.dispatch(created,context:expected,access:access)
                    try fence.requireValid();guard generation==ticket else { throw CareerOfferReviewFailure.staleConfirmation }
                    let latest=try await observe(selected,intent:originalIntent,expected:expected,access:access)
                    guard original.effect==latest.receipt.effect,original.completedAt==latest.receipt.completedAt else { throw CareerOfferReviewFailure.unavailable }
                    try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                        try selected.admission.acknowledgeOfferReview(latest) { try Task.checkCancellation();try fence.requireValid();try access.requireValid() }
                    }
                } catch { try await selected.port.require(expected,access:access) }
                reply=try await status(request,selected:selected,expected:expected,access:access)
            case .check:
                let ticket=generation
                guard let value=try selected.admission.offerReviewSnapshot(),!value.acknowledged,value.intent.careerID==request.careerID else { throw CareerOfferReviewFailure.unresolved }
                let observed=try await observe(selected,intent:value.intent,expected:expected,access:access)
                guard generation==ticket else { throw CareerOfferReviewFailure.staleConfirmation };let token=try Self.confirmation()
                candidate=Candidate(observation:observed,context:expected,viewID:access.viewID,token:token,fence:NativeLoadFence(),intent:value.intent)
                reply=CareerOfferReviewBridgeReply(request:request,phase:"unknown",reason:"offer_review_receipt_ready",confirmation:token)
            case .confirm:
                guard let stored=candidate,stored.context==expected,stored.viewID==access.viewID,stored.token==request.confirmationID,
                      stored.intent.careerID==request.careerID,try selected.admission.offerReviewSnapshot()?.intent==stored.intent else { throw CareerOfferReviewFailure.staleConfirmation }
                activeFence=stored.fence
                try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                    try selected.admission.acknowledgeOfferReview(stored.observation) { try Task.checkCancellation();try stored.fence.requireValid();try access.requireValid() }
                };candidate=nil;reply=try await status(request,selected:selected,expected:expected,access:access)
            case .resume:
                guard let source=try selected.admission.offerReviewSource(careerID:request.careerID),source.acknowledged,
                      try selected.admission.cycleStage(careerID:request.careerID) == .review(source.intent.expectedVersion+1) else { throw CareerOfferReviewFailure.unresolved }
                try selected.admission.requireOfferReviewStageAvailable()
                guard try await selected.port.version(careerID:request.careerID,context:expected,access:access)==source.intent.expectedVersion+1 else { throw CareerOfferReviewFailure.versionChanged }
                let receipt=try await selected.port.receipt(source.intent,context:expected,access:access)
                try await selected.port.requireReviewed(source.intent,context:expected,access:access)
                guard receipt.completed,receipt.effect==source.receipt.effect,receipt.completedAt==source.receipt.completedAt,
                      try selected.admission.offerReviewSource(careerID:request.careerID)==source,
                      try selected.admission.cycleStage(careerID:request.careerID) == .review(source.intent.expectedVersion+1),
                      try await selected.port.version(careerID:request.careerID,context:expected,access:access)==source.intent.expectedVersion+1,
                      let effect=try MatchJSON.parse(receipt.rawJSON)["effect"] as? [String:Any] else { throw CareerOfferReviewFailure.versionChanged }
                reply=CareerOfferReviewBridgeReply(request:request,phase:"confirmed",result:["resultingVersion":source.intent.expectedVersion+1,"review":effect])
            }
            try await selected.port.require(expected,access:access);return reply
        } catch {
            if [.check,.confirm].contains(request.action) { invalidateConfirmation() }
            if let safe=error as? CareerOfferReviewFailure { throw safe };throw CareerOfferReviewFailure.unavailable
        }
    }
    private func status(_ request:CareerOfferReviewBridgeRequest,selected:Session,expected:LoadSessionContext,access:NativeLoadAccess)async throws->CareerOfferReviewBridgeReply {
        switch try selected.admission.cycleStage(careerID:request.careerID) {
        case .recover(.offerReview):return CareerOfferReviewBridgeReply(request:request,phase:"unknown",reason:"offer_review_check_saved_outcome")
        case .review:return CareerOfferReviewBridgeReply(request:request,phase:"confirmed")
        case .recover,.match,.empty:return CareerOfferReviewBridgeReply(request:request,phase:"empty")
        case .blockedOtherCareer,.unavailable:return CareerOfferReviewBridgeReply(request:request,phase:"unavailable",reason:"offer_review_other_command_pending")
        default:break
        }
        do {
            _=try await selected.port.batch(careerID:request.careerID,context:expected,access:access)
            return CareerOfferReviewBridgeReply(request:request,phase:"due")
        } catch { try await selected.port.require(expected,access:access);return CareerOfferReviewBridgeReply(request:request,phase:"unavailable",reason:"offer_review_batch_unavailable") }
    }
    private func observe(_ selected:Session,intent:OfferReviewIntent,expected:LoadSessionContext,access:NativeLoadAccess)async throws->OfferReviewObservation {
        let lookup=try selected.admission.beginOfferReviewObservation()
        do {
            let receipt=try await selected.port.receipt(intent,context:expected,access:access);guard receipt.completed else { throw CareerOfferReviewFailure.unresolved }
            return try selected.admission.observeOfferReview(lookup,data:receipt.rawJSON)
        } catch { _=try? selected.admission.observeOfferReview(lookup,data:nil);throw error }
    }
    private static func confirmation()throws->String {
        var bytes=[UInt8](repeating:0,count:32);guard bytes.withUnsafeMutableBytes({SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!)})==errSecSuccess else { throw CareerOfferReviewFailure.unavailable }
        return Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
}
