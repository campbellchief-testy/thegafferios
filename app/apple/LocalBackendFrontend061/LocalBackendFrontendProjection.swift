import Foundation

/// Setup capabilities are derived from actual049 data and retained natively, never JS array indexes.
internal struct LocalBackendFrontendSetup {
    struct Club {let source:String,display:String,countryID:String}
    let value:LocalJSONValue
    private let countries:[String:LocalCountryCatalogue.Country],clubs:[String:Club]
    init(bundle:GameDataBundle,catalogue:LocalCountryCatalogue)throws {
        let source=try LocalCareerSetup.project(bundle:bundle,catalogue:catalogue)
        var countries:[String:LocalCountryCatalogue.Country]=[:],clubs:[String:Club]=[:],countryRows:[LocalJSONValue]=[],clubRows:[LocalJSONValue]=[]
        for country in catalogue.countries {
            let id=GameDataBundle.hash(Data(("backend061-country:v1|"+LocalCountryCatalogue.sha256+"|"+country.code).utf8))
            countries[id]=country;countryRows.append(.object(["optionID":.string(id),"label":.string(country.name),"code":.string(country.code),"playable":.bool(country.playable)]))
        }
        clubRows.append(.object(["optionID":.string("custom"),"label":.string("Custom club"),"division":.string(GameDataBundle.divisionOrder[0]),"countryOptionID":.null,"playable":.bool(true),"kind":.string("customName")]))
        guard let leagues=source["leagues"]?.array else{throw LocalBackendFrontendFailure.projectionUnavailable}
        for league in leagues {
            guard let division=league["name"]?.string,let countryName=league["country"]?.string,let rows=league["clubs"]?.array else{throw LocalBackendFrontendFailure.projectionUnavailable}
            let matching=countries.filter{$0.value.playable && $0.value.name == countryName}
            guard matching.count==1,let countryID=matching.first?.key else{throw LocalBackendFrontendFailure.projectionUnavailable}
            for row in rows {
                guard let name=row["name"]?.string else{throw LocalBackendFrontendFailure.projectionUnavailable}
                let display=bundle.value["club_metadata"]?[name]?["admin_name"]?.string ?? name
                let id=GameDataBundle.hash(Data(("backend061-club:v1|"+GameDataBundle.sha256+"|"+name).utf8))
                guard clubs[id]==nil else{throw LocalBackendFrontendFailure.projectionUnavailable}
                clubs[id]=Club(source:name,display:display,countryID:countryID)
                clubRows.append(.object(["optionID":.string(id),"label":.string(display),"division":.string(division),"countryOptionID":.string(countryID),"playable":.bool(true),"kind":.string("club")]))
            }
        }
        self.countries=countries;self.clubs=clubs;value = .object(["countryOptions":.array(countryRows),"clubOptions":.array(clubRows)])
    }
    func resolve(_ fields:[String:LocalJSONValue])throws->(career:String,club:String,country:String) {
        let name=try LocalBackendFrontendRequest.text(fields["careerName"],limit:128),clubID=try LocalBackendFrontendRequest.option(fields["clubOptionID"]),countryID=try LocalBackendFrontendRequest.option(fields["countryOptionID"])
        guard let country=countries[countryID],country.playable else{throw LocalBackendFrontendFailure.invalidRequest}
        if clubID == "custom" {return(name,try LocalBackendFrontendRequest.text(fields["customClubName"],limit:128),country.name)}
        guard fields["customClubName"]==nil,let club=clubs[clubID],club.countryID == countryID else{throw LocalBackendFrontendFailure.invalidRequest}
        return(name,club.display,country.name)
    }
}

internal enum LocalBackendFrontendProjection {
    static let libraryCaps=["createCareer","loadCareer","resumeCurrent","finishPending","currentSave","namedSaveSlots","deleteCareer"]
    static let careerCaps=["teamAdvice","playFirstFriendly","playNextFriendly","processWeekly","acknowledgeWeekly","renewExpiredPlayer","releaseExpiredPlayer","signTrialist","retainTrialist","releaseTrialist","keepOffersOpen","currentSave","finishPending","namedSaveSlots","deleteCareer"]
    static let managedEconomyCaps=["listPlayer","withdrawListing","shortlistPlayer","removeShortlistPlayer","acceptIncomingOffer","rejectIncomingOffer","moveToReserves","moveToMainSquad"]
    static let acquisitionCaps=["bidPlayer","offerTransferContract","reopenTransferContract","cancelTransferContract","negotiateFreeAgent","offerFreeAgentContract","reopenFreeAgentContract","cancelFreeAgentContract"]
    static let ordinaryContractCaps=["renewPlayer","releasePlayer"]
    static let financeAllocationCaps=["reallocateWageBudget","allocateBudget"]
    static let youthDevelopmentCaps=["addTrialist","setDevelopmentPlan"]
    static let employmentCaps=["advanceUnemployedWeek","acknowledgeAppointment","setJobInterest","applyJob","respondJobOffer","respondApproach"]
    static let stadiumCaps=["requestStadium"]
    static let liveManagementCaps=["setLiveFormation","makeLiveSubstitution"]
    static func capabilities(_ keys:[String],enabled:Set<String>)->LocalJSONValue {.object(Dictionary(uniqueKeysWithValues:keys.map{($0,.bool(enabled.contains($0)))}))}
    static func common(_ capture:SQLiteStoreCapture,origin:LocalOrigin,pending:LocalJSONValue,version:Int=1)->[String:LocalJSONValue] {
        ["schemaVersion":.integer(Int64(version)),"accountRevision":.integer(capture.account.revision),"nativeAccountEpoch":.string(origin.nativeAccountEpoch),"viewEpoch":.string(origin.viewEpoch),"draftScope":.string(capture.draftScope),"credits":.object(["balance":.integer(capture.account.balance),"unlimited":.bool(false)]),"pendingAction":pending]
    }
    static func library(_ capture:SQLiteStoreCapture,origin:LocalOrigin,setup:LocalBackendFrontendSetup,pending:LocalJSONValue,canSave:Bool,version:Int=1)throws->LocalJSONValue {
        var d=common(capture,origin:origin,pending:pending,version:version)
        let currentWeek=try capture.currentRecord.map{try LocalCalendarViews.currentWeek($0.world)}
        d["careers"] = .array(capture.account.careers.map{ career in
            var row:[String:LocalJSONValue] = ["id":.string(career.careerID),"name":.string(career.name),"clubName":.string(career.clubName),"season":.integer(career.season),"displayedWeek":.integer(career.careerID == capture.account.currentCareerID ? Int64(currentWeek ?? Int(career.week)):career.week),"careerBlobRevision":.integer(career.revision)]
            if version == 2 {row["namedSaveSlots"] = .array(capture.manualSlots.filter{$0.reference.careerID == career.careerID}.map{.object(["name":.string($0.name),"savedAt":.string($0.savedAt)])})}
            return .object(row)
        })
        d["currentCareerID"]=capture.account.currentCareerID.map(LocalJSONValue.string) ?? .null;d["setup"]=setup.value
        var enabled:Set<String>=[]
        if pending == .null {enabled.insert("createCareer");if capture.account.balance>0 && !capture.account.careers.isEmpty{enabled.insert("loadCareer")};if canSave{enabled.insert("currentSave");if version == 2{enabled.insert("namedSaveSlots")}};if version == 2 && !capture.account.careers.isEmpty{enabled.insert("deleteCareer")}}
        if capture.currentReference != nil {enabled.insert("resumeCurrent")}
        if pending["canFinish"] == .bool(true){enabled.insert("finishPending")}
        d["capabilities"]=capabilities(libraryCaps,enabled:enabled);return .object(d)
    }
    /// Only a genuinely Office-ready record uses the existing Snapshot surface in this first subset.
    /// Other actual continuations stay in a required-step Library, never relabelled Office.
    static func snapshot(_ capture:SQLiteStoreCapture,origin:LocalOrigin,catalogue:LocalCountryCatalogue,canSave:Bool,version:Int=1,current:SQLiteOwnedBackendOperation?=nil,match:SQLiteOwnedBackendOperation?=nil,weekly:SQLiteOwnedBackendOperation?=nil,enabled:Set<String>=[])throws->LocalJSONValue {
        guard capture.account.pending==nil,let record=capture.currentRecord,let ref=capture.currentReference,(version == 2 || record.continuation == .office) else{throw LocalBackendFrontendFailure.projectionUnavailable}
        let football=try LocalPreparedFootballReads.football(world:record.world)
        guard let club=football["club"]?["club"],let divisions=football["divisions"]?["divisions"],let fixtures=football["fixtures"]?["fixtures"],let squad=football["squad"],let calendar=football["calendar"],let week=calendar["calendar"]?["week"]?.integer else{throw LocalBackendFrontendFailure.projectionUnavailable}
        var d=common(capture,origin:origin,pending:.null,version:version)
        d["careerBlobRevision"] = .integer(ref.revision)
        d["career"] = .object(["id":.string(record.careerID),"name":.string(record.name),"club_name":.string(ref.clubName),"season":.integer(ref.season),"game_week":.integer(week),"last_saved_at":.null,"save_mode":.string("current-only")])
        d["football"] = .object(["club":club,"squad":squad,"divisions":divisions,"fixtures":fixtures,"calendar":calendar])
        d["economy"]=try LocalPublicViews.economy(world:record.world);d["living"]=try LocalPublicViews.living(world:record.world,catalogue:catalogue)
        if var selection=record.selection?.object {
            selection.removeValue(forKey:"user_controlled");selection.removeValue(forKey:"compact_frames")
            d["selection"] = .object(selection)
        }else{d["selection"] = .null}
        d["presentation"] = version == 2 ? try presentation(record:record,current:current,match:match):.null
        if version == 2 {d["liveManagement"] = try liveManagement(record:record,match:match,enabled:enabled,version:ref.revision)}
        if version == 2 {
            guard let current else{throw LocalBackendFrontendFailure.projectionUnavailable}
            if LocalLegacyContinuation.isBridgeFamily(current.descriptor.request.family){try LocalLegacyContinuation.validateLegacy(record)}
            if record.continuation == .weeklyPresentation {
                guard let saved=record.weekly else{throw LocalBackendFrontendFailure.projectionUnavailable}
                if !LocalLegacyContinuation.isBridgeFamily(current.descriptor.request.family) {
                    guard let match,let weekly,try LocalStoreCodec.bytes(saved,maximumBytes:LocalCareerRecord.detailLimit) == LocalStoreCodec.bytes(weekly.record.weekly ?? .null,maximumBytes:LocalCareerRecord.detailLimit),try LocalWeeklyIntervalComputation.projectLedger(world:weekly.record.world,originalMatchWorld:match.record.world,sourceMatchOperationID:match.descriptor.operationID) == weekly.outcome.value["detail"]else{throw LocalBackendFrontendFailure.projectionUnavailable}
                    try LocalIntervalEffectSupport.decisionContext(record.world,weekly.record.world)
                }
            }
            if [.matchPresentation,.weeklyDue].contains(record.continuation),d["presentation"] == .null{throw LocalBackendFrontendFailure.projectionUnavailable}
        }
        d["weekly"]=record.weekly ?? .null;d["continuation"] = .string(record.continuation.rawValue)
        d["capabilities"]=capabilities(version == 2 ? careerCaps+["playMatch","advancePreseasonWeek"]+managedEconomyCaps+acquisitionCaps+ordinaryContractCaps+financeAllocationCaps+youthDevelopmentCaps+employmentCaps+stadiumCaps+liveManagementCaps:careerCaps,enabled:version == 2 ? enabled:(canSave ? ["currentSave"]:[]))
        return .object(d)
    }
    private static func liveManagement(record:LocalCareerRecord,match:SQLiteOwnedBackendOperation?,enabled:Set<String>,version:Int64)throws->LocalJSONValue {
        guard enabled.contains("setLiveFormation"),let match,let raw=match.outcome.value["report_identity"]?["fixture_index"]?.integer,let fixture=Int(exactly:raw),let management=try LocalLiveMatchManagementSupport.report(record.world,fixtureIndex:fixture)["live_management"]?.object,let formation=management["formation"]?.string else{return .null}
        let lineup=try LocalLiveMatchManagementSupport.lineup(management["lineup"]),tactics=try LocalTeamTactics.normalize(LocalLiveMatchManagementSupport.tactics(management["tactics"])),players=try LocalLiveMatchManagementSupport.players(record.world),publicLineup=try LocalLiveMatchManagementSupport.publicLineup(players:players,management:management,lineup:lineup,formation:formation,tactics:tactics),used=try LocalLiveMatchManagementSupport.integer(management["substitutions_used"])
        guard (0...3).contains(used)else{throw LocalBackendFrontendFailure.projectionUnavailable}
        return .object(["version":.integer(version),"fixture_index":.integer(raw),"formation":.string(formation),"tactics":.object(tactics.mapValues(LocalJSONValue.string)),"substitutions_used":.integer(Int64(used)),"lineup":.array(publicLineup)])
    }
    static func advice(_ capture:SQLiteStoreCapture,origin:LocalOrigin,selection:LocalJSONValue)throws->LocalJSONValue {
        guard let ref=capture.currentReference else{throw LocalBackendFrontendFailure.projectionUnavailable}
        var d=common(capture,origin:origin,pending:.null,version:2);d.removeValue(forKey:"credits");d.removeValue(forKey:"pendingAction")
        d["careerID"] = .string(ref.careerID);d["careerBlobRevision"] = .integer(ref.revision);d["selection"]=selection;return .object(d)
    }
    private static func compact(_ report:LocalJSONValue,timeline:[LocalJSONValue])->LocalJSONValue {
        let keys=["fixture_index","fixture_date","competition","competition_round","home_club","away_club","home_goals","away_goals","penalties"]
        var d=Dictionary(uniqueKeysWithValues:keys.map{($0,report[$0] ?? .null)});d["timeline"] = .array(timeline);return .object(d)
    }
    private static func full(_ report:LocalJSONValue?,identity:LocalJSONValue)->LocalJSONValue? {
        guard let report,report.object != nil,report["frames"]?.array != nil,report["timeline"]?.array != nil,report["lineups"]?.object != nil,let mode=report["playback_mode"]?.string,LocalPlaybackMode(rawValue:mode) != nil else{return nil}
        for key in ["fixture_index","fixture_date","competition","competition_round","home_club","away_club","home_goals","away_goals","penalties"] {guard report[key] == identity[key]else{return nil}}
        return report
    }
    private static func presentation(record:LocalCareerRecord,current:SQLiteOwnedBackendOperation?,match:SQLiteOwnedBackendOperation?)throws->LocalJSONValue {
        guard let current else{throw LocalBackendFrontendFailure.projectionUnavailable}
        if LocalLegacyContinuation.isBridgeFamily(current.descriptor.request.family) {
            try LocalLegacyContinuation.validateLegacy(record)
            guard let retained=record.compact else{return .null}
            if let report=full(record.report,identity:retained){return .object(["kind":.string("full"),"report":report])}
            guard let actions=retained["timeline"]?.array else{throw LocalBackendFrontendFailure.projectionUnavailable}
            let rows=try actions.enumerated().map{index,action->LocalJSONValue in guard action["action_id"] == .string(String(format:"A%03d",index+1)),let minute=action["minute"]?.integer,(0...180).contains(minute)else{throw LocalBackendFrontendFailure.projectionUnavailable};return .object(["action_id":action["action_id"]!,"minute":.integer(minute),"commentary":.string(LocalTimelineProjector.commentary(action))])}
            return .object(["kind":.string("compact"),"summary":compact(retained,timeline:rows)])
        }
        guard let match else{return .null}
        _=try LocalOwnedMatchSummary.validateMatch(match)
        let identity=match.outcome.value["report_identity"]!
        if let report=full(match.record.report,identity:identity){return .object(["kind":.string("full"),"report":report])}
        let summary=try LocalOwnedMatchSummary.project(match)
        guard let timeline=summary["timeline"]?.array else{throw LocalBackendFrontendFailure.projectionUnavailable}
        // Whitelist public effect/timeline only; account/genesis/operation/reference envelope stays native.
        return .object(["kind":.string("compact"),"summary":compact(identity,timeline:timeline)])
    }

}
