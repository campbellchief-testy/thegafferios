import Foundation
import CoreFoundation

public struct OfferReviewEffect: Equatable {
    public let sourceMatchOperationID:String
    public let weeklyOperationID:String
    public let offerKeys:[String]
    public let reviewedOffers:[OfferReviewDescriptor]
    public let pendingOfferCount:Int
    public init(object:[String:Any],matching intent:OfferReviewIntent)throws {
        try MatchJSON.keys(object,["source_match_operation_id","weekly_operation_id","offer_keys","reviewed_offers","pending_offer_count","unreviewed_pending_offer_count"],exact:true)
        guard object["source_match_operation_id"] as? String==intent.sourceMatchOperationID,object["weekly_operation_id"] as? String==intent.weeklyOperationID,
              let keys=object["offer_keys"] as? [String],keys==intent.offerKeys,
              try MatchJSON.integer(object["pending_offer_count"],min:keys.count)==intent.pendingOfferCount,
              try MatchJSON.integer(object["unreviewed_pending_offer_count"])==0 else { throw OfferReviewCoreFailure.invalidReceipt }
        let rows=try MatchJSON.array(object["reviewed_offers"])
        guard rows.count==intent.descriptors.count else { throw OfferReviewCoreFailure.invalidReceipt }
        var descriptors:[OfferReviewDescriptor]=[]
        for (value,expected) in zip(rows,intent.descriptors) {
            guard var row=value as? [String:Any] else { throw OfferReviewCoreFailure.invalidReceipt }
            try MatchJSON.keys(row,["offer_key","selection_key","club_name","amount_minor_units","status","reviewed"],exact:true)
            guard row["status"] as? String=="pending",let reviewed=row["reviewed"] as? NSNumber,CFGetTypeID(reviewed)==CFBooleanGetTypeID(),reviewed.boolValue else { throw OfferReviewCoreFailure.invalidReceipt }
            row.removeValue(forKey:"status");row.removeValue(forKey:"reviewed")
            let descriptor=try OfferReviewDescriptor(object:row)
            guard descriptor==expected else { throw OfferReviewCoreFailure.invalidReceipt };descriptors.append(descriptor)
        }
        sourceMatchOperationID=intent.sourceMatchOperationID;weeklyOperationID=intent.weeklyOperationID;offerKeys=keys;reviewedOffers=descriptors;pendingOfferCount=intent.pendingOfferCount
    }
}

public struct OfferReviewReceipt: Equatable {
    public let completed:Bool
    public let effect:OfferReviewEffect?
    public let completedAt:String?
    public let rawJSON:Data
    public init(data:Data,matching intent:OfferReviewIntent)throws {
        guard data.count<=512*1024 else { throw OfferReviewCoreFailure.invalidReceipt }
        let o=try MatchJSON.parse(data)
        try MatchJSON.keys(o,["schema_version","family","account_id","career_id","operation_id","intent_sha256","expected_version","result_version","status","effect","completed_at"],exact:true)
        guard try MatchJSON.integer(o["schema_version"])==1,o["family"] as? String=="career-offer-review",
              try MatchJSON.integer(o["account_id"],min:1)==intent.scope.accountID,try MatchJSON.integer(o["career_id"],min:1)==intent.careerID,
              o["operation_id"] as? String==intent.operationID else { throw OfferReviewCoreFailure.invalidReceipt }
        completed=try MatchJSON.choice(o["status"],["completed","not_observed"])=="completed"
        if completed {
            guard o["intent_sha256"] as? String==intent.digest,
                  try MatchJSON.integer(o["expected_version"],min:1,max:MatchJSON.max-1)==intent.expectedVersion,
                  try MatchJSON.integer(o["result_version"],min:2)==intent.expectedVersion+1,
                  let fields=o["effect"] as? [String:Any],let time=o["completed_at"] as? String,MatchReceipt.validTime(time) else { throw OfferReviewCoreFailure.invalidReceipt }
            effect=try OfferReviewEffect(object:fields,matching:intent);completedAt=time
        } else {
            guard ["intent_sha256","expected_version","result_version","effect","completed_at"].allSatisfy({o[$0] is NSNull}) else { throw OfferReviewCoreFailure.invalidReceipt }
            effect=nil;completedAt=nil
        };rawJSON=data
    }
}
