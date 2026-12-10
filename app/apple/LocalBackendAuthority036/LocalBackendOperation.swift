import Foundation

internal enum LocalBackendFailure: Error { case unavailable, conflict, incompatibleContext, invalidRequest, invalidEvidence, alreadySettled, alreadyReviewed }
internal enum LocalBackendPresentationAcknowledgement {
    case weekly(sourceMatch:String,sourceWeekly:String)
    case seasonAdvancedMatch(sourceMatch:String)
}
internal enum LocalBackendRequest {
    case create(seed:Int64,name:String,country:String)
    case createNamed(seed:Int64,careerName:String,clubName:String,country:String)
    case save
    case adoptLegacy(sourceReference:LocalCareerReference)
    case legacyContinuation(action:LocalLegacyContinuationAction)
    case manualSave(slotName:String,savedAt:String)
    case match(fixtureIndex:Int,selection:LocalMatchSelection,mode:LocalPlaybackMode)
    case economy(LocalEconomyCommand), living(LocalLivingCommand)
    case live(fixtureIndex:Int,command:LocalLiveMatchCommand)
    case completeSeason
    case weekly(sourceMatch:String)
    case acknowledgePresentation(LocalBackendPresentationAcknowledgement)
    case decision(sourceMatch:String,sourceWeekly:String,decision:LocalPendingClubDecision)
    case keepOffersOpen(keys:[String])
    /// Closed typed projection: source=nil is legal for these two creation variants ONLY.
    var creationArguments:LocalBackendCreationArguments? {
        switch self {
        case let .create(seed,name,country):return LocalBackendCreationArguments(seed:seed,careerName:name,clubName:name,country:country)
        case let .createNamed(seed,careerName,clubName,country):return LocalBackendCreationArguments(seed:seed,careerName:careerName,clubName:clubName,country:country)
        default:return nil
        }
    }
    var family:String {
        switch self {case .create,.createNamed:return "create";case .save:return "save";case .adoptLegacy:return "legacy-adoption";case .legacyContinuation:return "legacy-continuation";case .manualSave:return "manual-save";case .match:return "match";case .economy:return "economy";case .living:return "living";case .live:return "live";case .completeSeason:return "complete-season";case .weekly:return "weekly";case .acknowledgePresentation:return "presentation-acknowledgement";case .decision:return "decision";case .keepOffersOpen:return "offer-review"}
    }
}
/// Computational arguments, not an account/ownership proof or a new creation framework.
internal struct LocalBackendCreationArguments {
    let seed:Int64
    let careerName:String
    let clubName:String
    let country:String
    static func validateNamedLabels(careerName:String,clubName:String)throws {
        // Source display-label max80 scalars plus the existing record's narrower byte adapter.
        guard !careerName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              careerName.unicodeScalars.count<=80,careerName.utf8.count<=128,
              !clubName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,clubName.utf8.count<=128 else{throw LocalBackendFailure.invalidRequest}
    }
    func validateCountry(_ catalogue:LocalCountryCatalogue)throws {
        guard catalogue.countries.contains(where:{$0.playable && $0.name.utf8.elementsEqual(country.utf8)})else{throw LocalBackendFailure.invalidRequest}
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
        guard let family=d["family"]?.string,["create","save","manual-save","legacy-adoption","legacy-continuation","match","economy","living","live","complete-season","weekly","decision","offer-review","presentation-acknowledgement"].contains(family),case .bool(_)?=d["season_advanced"],d["detail"]?.object != nil else{throw LocalBackendFailure.invalidEvidence}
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
        else if family == "presentation-acknowledgement" {
            let detail=try LocalStoreCodec.object(d["detail"]!,keys:["acknowledgement_version","mode","continuation"])
            guard detail["acknowledgement_version"] == .integer(1),["office","requiredChoices"].contains(detail["continuation"]?.string ?? ""),
                  d["source_match"] != .null,activeMatch.object != nil else{throw LocalBackendFailure.invalidEvidence}
            let match=try LocalCareerReference(json:activeMatch)
            guard d["source_match"] == .string(match.blobKey)else{throw LocalBackendFailure.invalidEvidence}
            switch detail["mode"] {
            case .string("weekly"):
                guard d["source_weekly"] != .null,activeWeekly.object != nil else{throw LocalBackendFailure.invalidEvidence}
                let weekly=try LocalCareerReference(json:activeWeekly)
                guard d["source_weekly"] == .string(weekly.blobKey),weekly.careerID == match.careerID,weekly.revision>match.revision else{throw LocalBackendFailure.invalidEvidence}
            case .string("season-advanced-match"):
                guard d["source_weekly"] == .null,activeWeekly == .null else{throw LocalBackendFailure.invalidEvidence}
            default:throw LocalBackendFailure.invalidEvidence
            }
        }
        else{guard d["source_match"] == .null,d["source_weekly"] == .null else{throw LocalBackendFailure.invalidEvidence}}
        if family == "manual-save" {
            let detail=try LocalStoreCodec.object(d["detail"]!,keys:["slot_name","saved_at"])
            _=try LocalNamedManualSaves.detail(name:LocalStoreCodec.string(detail,"slot_name"),savedAt:LocalStoreCodec.string(detail,"saved_at"))
        }
        if LocalLegacyContinuation.isBridgeFamily(family) {
            guard activeMatch == .null,activeWeekly == .null else{throw LocalBackendFailure.invalidEvidence}
            if family == "legacy-adoption" {
                let detail=try LocalStoreCodec.object(d["detail"]!,keys:["adoption_version","source_reference","source_blob_sha256","source_record_sha256","source_world_sha256","adopted_rule_fingerprint"])
                let ref=try LocalCareerReference(json:detail["source_reference"]!)
                guard detail["adoption_version"] == .integer(1),detail["source_blob_sha256"] == .string(ref.blobHash)else{throw LocalBackendFailure.invalidEvidence}
                for key in ["source_record_sha256","source_world_sha256","adopted_rule_fingerprint"]{guard let hash=detail[key]?.string,LocalStoreCodec.isHash(hash)else{throw LocalBackendFailure.invalidEvidence}}
            }else{
                let detail=try LocalStoreCodec.object(d["detail"]!,keys:["continuation_version","source_reference","action","effect"])
                guard detail["continuation_version"] == .integer(1),detail["effect"]?.object != nil else{throw LocalBackendFailure.invalidEvidence}
                _=try LocalCareerReference(json:detail["source_reference"]!);_=try LocalBackendOperationCodec.legacyAction(detail["action"]!)
            }
        }
        _=try LocalStoreCodec.bytes(value,maximumBytes:LocalCareerRecord.detailLimit);self.value=value
    }
}
