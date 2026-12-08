import Foundation

public enum CareerOfferReviewFailure:String,Error {
    case forbidden="offer_review_forbidden",busy="offer_review_busy",contextChanged="offer_review_context_changed",unresolved="offer_review_unresolved"
    case unavailable="offer_review_unavailable",staleConfirmation="offer_review_stale_confirmation",versionChanged="offer_review_version_changed",batchChanged="offer_review_batch_changed"
}
public enum CareerOfferReviewAction:String {
    case status="careerOfferReviewStatus",begin="beginOfferReview",check="checkOfferReviewReceipt",confirm="confirmOfferReview",resume="resumeOfferReviewWithoutSubmission"
}
public struct CareerOfferReviewBridgeRequest {
    public let action:CareerOfferReviewAction
    public let accountID:Int
    public let epoch:Int
    public let careerID:Int
    public let expectedVersion:Int?
    public let confirmationID:String?
    public static func recognizes(_ body:Any)->Bool { guard let o=body as? [String:Any],let a=o["action"] as? String else { return false };return CareerOfferReviewAction(rawValue:a) != nil }
    public init(body:Any,binding:String)throws {
        guard let o=body as? [String:Any],CareerLoadBridgeRequest.integer(o["version"])==1,!binding.isEmpty,o["binding"] as? String==binding,
              let name=o["action"] as? String,let action=CareerOfferReviewAction(rawValue:name),
              let account=CareerLoadBridgeRequest.integer(o["accountID"]),account>0,let epoch=CareerLoadBridgeRequest.integer(o["epoch"]),
              let career=CareerLoadBridgeRequest.integer(o["careerID"]),career>0 else { throw CareerOfferReviewFailure.forbidden }
        var keys:Set<String>=["version","binding","action","accountID","epoch","careerID"]
        if action == .begin { keys.insert("expected_version") };if action == .confirm { keys.insert("confirmationID") }
        guard Set(o.keys)==keys,JSONSerialization.isValidJSONObject(o),let data=try? JSONSerialization.data(withJSONObject:o),data.count<=2048 else { throw CareerOfferReviewFailure.forbidden }
        let version=CareerLoadBridgeRequest.integer(o["expected_version"]),token=o["confirmationID"] as? String
        if action == .begin { guard let version,version>0,version<MatchJSON.max else { throw CareerOfferReviewFailure.forbidden } }
        if action == .confirm,!CareerLoadBridgeRequest.validConfirmation(token ?? "") { throw CareerOfferReviewFailure.forbidden }
        self.action=action;accountID=account;self.epoch=epoch;careerID=career;expectedVersion=version;confirmationID=token
    }
}
public struct CareerOfferReviewBridgeReply {
    public let object:[String:Any]
    init(request:CareerOfferReviewBridgeRequest,phase:String,reason:String?=nil,confirmation:String?=nil,result:[String:Any]?=nil) {
        var o:[String:Any]=["accountID":request.accountID,"epoch":request.epoch,"careerID":request.careerID,"phase":phase,"reason":reason as Any? ?? NSNull(),"canCheckReceipt":phase=="unknown","canContinue":confirmation != nil,"canResume":phase=="confirmed"]
        if let confirmation { o["confirmationID"]=confirmation };if let result { o["result"]=result };object=o
    }
}
