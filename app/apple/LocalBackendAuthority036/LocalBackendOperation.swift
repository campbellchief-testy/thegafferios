import Foundation

internal enum LocalBackendFailure: Error { case unavailable, conflict, incompatibleContext, invalidRequest, invalidEvidence, alreadySettled, alreadyReviewed }
internal enum LocalBackendRequest {
    case create(seed:Int64,name:String,country:String)
    case save
    case manualSave(slotName:String,savedAt:String)
    case match(fixtureIndex:Int,selection:LocalMatchSelection,mode:LocalPlaybackMode)
    case economy(LocalEconomyCommand), living(LocalLivingCommand)
    case live(fixtureIndex:Int,command:LocalLiveMatchCommand)
    case completeSeason
    case weekly(sourceMatch:String)
    case decision(sourceMatch:String,sourceWeekly:String,decision:LocalPendingClubDecision)
    case keepOffersOpen(keys:[String])
    var family:String {
        switch self {case .create:return "create";case .save:return "save";case .manualSave:return "manual-save";case .match:return "match";case .economy:return "economy";case .living:return "living";case .live:return "live";case .completeSeason:return "complete-season";case .weekly:return "weekly";case .decision:return "decision";case .keepOffersOpen:return "offer-review"}
    }
}
/// Native bootstrap supplies this pinned context; a valid hash is not a claim of build attestation.
internal struct LocalBackendRuleContext: Equatable {
    let fingerprint:String
    init(fingerprint:String) throws { guard LocalStoreCodec.isHash(fingerprint) else { throw LocalBackendFailure.invalidRequest };self.fingerprint=fingerprint }
}
internal struct LocalBackendDescriptor {
    let operationID:String
    let request:LocalBackendRequest
    let context:LocalBackendRuleContext
    let sourceWorldHash:String?
    let cupOrder:[String],europeanOrder:[String],planOrder:[String],rejectedOfferOrder:[String]
    var intent:String { get throws { try GameDataBundle.hash(LocalBackendOperationCodec.request(request).encoded(maximumBytes:LocalCareerRecord.detailLimit)) } }
}
internal struct LocalBackendOutcome {
    let value:LocalJSONValue
    init(_ value:LocalJSONValue) throws {
        let d=try LocalStoreCodec.object(value,keys:["family","fixture_index","report_identity","source_match","source_weekly","season_advanced","detail","active_match","active_weekly"])
        guard let family=d["family"]?.string,["create","save","manual-save","match","economy","living","live","complete-season","weekly","decision","offer-review"].contains(family),case .bool(_)?=d["season_advanced"],d["detail"]?.object != nil else{throw LocalBackendFailure.invalidEvidence}
        for key in ["source_match","source_weekly"] {guard d[key] == .null || d[key]?.string != nil else{throw LocalBackendFailure.invalidEvidence}}
        for key in ["source_match","source_weekly"] {if let value=d[key]?.string{_=try LocalBackendOperationCodec.operationParts(value)}}
        for key in ["active_match","active_weekly"] {
            guard let value=d[key] else{throw LocalBackendFailure.invalidEvidence}
            if value == .null || value == .string("self"){continue}
            _=try LocalCareerReference(json:value)
        }
        guard d["fixture_index"] == .null || d["fixture_index"]?.integer != nil,d["report_identity"] == .null || d["report_identity"]?.object != nil else{throw LocalBackendFailure.invalidEvidence}
        let activeMatch=d["active_match"]!,activeWeekly=d["active_weekly"]!
        if family == "match"{guard activeMatch == .string("self"),activeWeekly == .null else{throw LocalBackendFailure.invalidEvidence}}
        else if family == "weekly"{guard activeMatch.object != nil,activeWeekly == .string("self")else{throw LocalBackendFailure.invalidEvidence}}
        else{guard activeMatch != .string("self"),activeWeekly != .string("self")else{throw LocalBackendFailure.invalidEvidence}}
        guard activeWeekly == .null || activeMatch != .null else{throw LocalBackendFailure.invalidEvidence}
        if family == "match" {
            guard let index=d["fixture_index"]?.integer,index>=(-4),let identity=d["report_identity"]?.object,identity["fixture_index"] == .integer(index),d["source_match"] == .null,d["source_weekly"] == .null else{throw LocalBackendFailure.invalidEvidence}
            let keys:Set<String>=["report_version","fixture_index","fixture_date","competition","competition_round","home_club_key","away_club_key","home_club","away_club","home_goals","away_goals","penalties","engine_version","final_seed","action_count","action_ids_sha256","report_identity_sha256"]
            guard Set(identity.keys) == keys else{throw LocalBackendFailure.invalidEvidence}
        }else{
            guard d["report_identity"] == .null,d["season_advanced"] == .bool(false)else{throw LocalBackendFailure.invalidEvidence}
            if family != "live"{guard d["fixture_index"] == .null else{throw LocalBackendFailure.invalidEvidence}}
        }
        if family == "weekly"{guard d["source_match"] != .null,d["source_weekly"] == .null else{throw LocalBackendFailure.invalidEvidence}}
        else if ["decision","offer-review"].contains(family){guard d["source_match"] != .null,d["source_weekly"] != .null else{throw LocalBackendFailure.invalidEvidence}}
        else{guard d["source_match"] == .null,d["source_weekly"] == .null else{throw LocalBackendFailure.invalidEvidence}}
        if family == "manual-save" {
            let detail=try LocalStoreCodec.object(d["detail"]!,keys:["slot_name","saved_at"])
            _=try LocalNamedManualSaves.detail(name:LocalStoreCodec.string(detail,"slot_name"),savedAt:LocalStoreCodec.string(detail,"saved_at"))
        }
        _=try LocalStoreCodec.bytes(value,maximumBytes:LocalCareerRecord.detailLimit);self.value=value
    }
}
