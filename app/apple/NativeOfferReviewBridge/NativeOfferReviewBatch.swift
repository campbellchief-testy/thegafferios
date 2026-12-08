import Foundation
import CoreFoundation

struct NativeOfferReviewBatch:Equatable {
    let version:Int
    let keys:[String]
    let witnessJSON:Data
    init(saved:[String:Any],economy:[String:Any],careerID:Int,reviewedIntent:OfferReviewIntent? = nil)throws {
        guard let career=saved["career"] as? [String:Any],try MatchJSON.integer(career["id"],min:1)==careerID,career["recovery_status"] as? String=="healthy",
              let state=saved["state"] as? [String:Any],let world=state["football"] as? [String:Any],
              let rawEconomy=world["economy"] as? [String:Any],let raw=rawEconomy["incoming_offers"] as? [[String:Any]],
              let visible=economy["incoming_offers"] as? [[String:Any]],visible.count==raw.count,
              let players=world["players"] as? [[String:Any]],let clubs=world["clubs"] as? [[String:Any]] else { throw CareerOfferReviewFailure.unavailable }
        version=try MatchJSON.integer(career["version"],min:1,max:MatchJSON.max-1)
        let human=try MatchJSON.integer(world["human_club_key"],max:clubs.count-1)
        var byPlayer:[Int:[String:Any]]=[:]
        for p in players { let key=try MatchJSON.integer(p["player_key"]);guard byPlayer[key]==nil else { throw CareerOfferReviewFailure.unavailable };byPlayer[key]=p }
        func reviewed(_ o:[String:Any])throws->Bool {
            guard let value=o["reviewed"] else { return false }
            guard let n=value as? NSNumber,CFGetTypeID(n)==CFBooleanGetTypeID() else { throw CareerOfferReviewFailure.unavailable };return n.boolValue
        }
        var seen=Set<String>(),keys:[String]=[],descriptors:[[String:Any]]=[],pending=0,unreviewed=0
        for (offer,pub) in zip(raw,visible) {
            guard let key=offer["offer_key"] as? String,OfferReviewIntent.validKey(key),seen.insert(key).inserted,
                  let status=offer["status"] as? String,!status.isEmpty,pub["offer_key"] as? String==key,pub["status"] as? String==status else { throw CareerOfferReviewFailure.batchChanged }
            let playerKey=try MatchJSON.integer(offer["player_key"]),buyer=try MatchJSON.integer(offer["club_key"],max:clubs.count-1),amount=try MatchJSON.integer(offer["amount_minor_units"],min:1)
            guard let player=byPlayer[playerKey],
                  let name=clubs[buyer]["name"] as? String,!name.isEmpty,name.utf8.count<=4096,
                  try MatchJSON.integer(pub["selection_key"])==playerKey,pub["club_name"] as? String==name,
                  try MatchJSON.integer(pub["amount_minor_units"],min:1)==amount,
                  try reviewed(offer)==reviewed(pub) else { throw CareerOfferReviewFailure.batchChanged }
            if status=="pending" {
                pending+=1
                let isReviewed=try reviewed(offer);if !isReviewed { unreviewed+=1 }
                if reviewedIntent?.offerKeys.contains(key) ?? !isReviewed {
                    if reviewedIntent != nil,!isReviewed { throw CareerOfferReviewFailure.batchChanged }
                    guard try MatchJSON.integer(player["club_key"],min:-1)==human,buyer != human else { throw CareerOfferReviewFailure.batchChanged }
                    keys.append(key);descriptors.append(["offer_key":key,"selection_key":playerKey,"club_name":name,"amount_minor_units":amount])
                }
            }
        }
        guard (1...10).contains(keys.count) else { throw CareerOfferReviewFailure.unavailable }
        if let reviewedIntent {
            guard keys==reviewedIntent.offerKeys,pending==reviewedIntent.pendingOfferCount,unreviewed==0,
                  try descriptors.map({try OfferReviewDescriptor(object:$0)})==reviewedIntent.descriptors else { throw CareerOfferReviewFailure.batchChanged }
        }
        self.keys=keys;witnessJSON=try JSONSerialization.data(withJSONObject:["pending_offer_count":pending,"offers":descriptors],options:[.sortedKeys,.withoutEscapingSlashes])
    }
}
