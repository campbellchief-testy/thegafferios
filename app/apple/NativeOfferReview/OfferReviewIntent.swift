import Foundation

public enum OfferReviewCoreFailure: Error { case invalidInput, invalidReceipt, pending, staleObservation }

public struct OfferReviewDescriptor: Equatable {
    public let offerKey:String
    public let selectionKey:Int
    public let clubName:String
    public let amountMinorUnits:Int
    public init(object:[String:Any])throws {
        try MatchJSON.keys(object,["offer_key","selection_key","club_name","amount_minor_units"],exact:true)
        guard let key=object["offer_key"] as? String,OfferReviewIntent.validKey(key) else { throw OfferReviewCoreFailure.invalidInput }
        offerKey=key;selectionKey=try MatchJSON.integer(object["selection_key"])
        clubName=try WeeklyEffect.text(object["club_name"],bytes:4096)
        amountMinorUnits=try MatchJSON.integer(object["amount_minor_units"],min:1)
    }
}

public struct OfferReviewIntent: Equatable {
    public let scope:JournalScope
    public let careerID:Int
    public let operationID:String
    public let expectedVersion:Int
    public let sourceMatchOperationID:String
    public let weeklyOperationID:String
    public let offerKeys:[String]
    public let descriptors:[OfferReviewDescriptor]
    public let pendingOfferCount:Int
    public let preimage:String
    public let digest:String
    public let submissionJSON:Data
    public let witnessJSON:Data
    public init(scope:JournalScope,careerID:Int,input:[String:Any],witness:[String:Any])throws {
        guard JournalScope.validID(careerID),JournalScope.validID(scope.accountID),let base=URL(string:scope.applicationBase),
              try JournalScope(applicationBase:base,accountID:scope.accountID,allowDebugLoopbackHTTP:true)==scope else { throw OfferReviewCoreFailure.invalidInput }
        try MatchJSON.keys(input,["operation_id","expected_version","source_match_operation_id","weekly_operation_id","offer_keys"],exact:true)
        guard let operation=input["operation_id"] as? String,let source=input["source_match_operation_id"] as? String,
              let weekly=input["weekly_operation_id"] as? String,[operation,source,weekly].allSatisfy(WeeklyIntent.validUUID) else { throw OfferReviewCoreFailure.invalidInput }
        let version=try MatchJSON.integer(input["expected_version"],min:1,max:MatchJSON.max-1)
        let values=try MatchJSON.array(input["offer_keys"])
        guard (1...10).contains(values.count) else { throw OfferReviewCoreFailure.invalidInput }
        let keys=try values.map { value -> String in guard let key=value as? String,Self.validKey(key) else { throw OfferReviewCoreFailure.invalidInput };return key }
        guard Set(keys).count==keys.count else { throw OfferReviewCoreFailure.invalidInput }
        try MatchJSON.keys(witness,["pending_offer_count","offers"],exact:true)
        let pending=try MatchJSON.integer(witness["pending_offer_count"],min:keys.count),rows=try MatchJSON.array(witness["offers"])
        guard rows.count==keys.count else { throw OfferReviewCoreFailure.invalidInput }
        let descriptors=try rows.map { value -> OfferReviewDescriptor in guard let row=value as? [String:Any] else { throw OfferReviewCoreFailure.invalidInput };return try OfferReviewDescriptor(object:row) }
        guard descriptors.map({$0.offerKey})==keys else { throw OfferReviewCoreFailure.invalidInput }
        let canonical:[Any]=["career-offer-review",1,scope.accountID,careerID,operation,version,source,weekly,keys]
        let preimage=try MatchJSON.preimage("career-offer-review:v1",canonical)
        self.scope=scope;self.careerID=careerID;operationID=operation;expectedVersion=version;sourceMatchOperationID=source;weeklyOperationID=weekly;offerKeys=keys;self.descriptors=descriptors;pendingOfferCount=pending;self.preimage=preimage;digest=journalSHA256(Data(preimage.utf8))
        submissionJSON=try JSONSerialization.data(withJSONObject:input,options:[.sortedKeys,.withoutEscapingSlashes])
        witnessJSON=try JSONSerialization.data(withJSONObject:witness,options:[.sortedKeys,.withoutEscapingSlashes])
    }
    public init(scope:JournalScope,careerID:Int,inputJSON:Data,witnessJSON:Data)throws {
        guard inputJSON.count<=16384,witnessJSON.count<=512*1024 else { throw OfferReviewCoreFailure.invalidInput }
        try self.init(scope:scope,careerID:careerID,input:MatchJSON.parse(inputJSON),witness:MatchJSON.parse(witnessJSON))
    }
    static func validKey(_ key:String)->Bool { key.range(of:"^[A-Za-z0-9._-]{1,50}\\z",options:.regularExpression) != nil }
}
