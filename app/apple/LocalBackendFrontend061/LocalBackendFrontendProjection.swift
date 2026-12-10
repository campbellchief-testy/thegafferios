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
    static func capabilities(_ keys:[String],enabled:Set<String>)->LocalJSONValue {.object(Dictionary(uniqueKeysWithValues:keys.map{($0,.bool(enabled.contains($0)))}))}
    static func common(_ capture:SQLiteStoreCapture,origin:LocalOrigin,pending:LocalJSONValue)->[String:LocalJSONValue] {
        ["schemaVersion":.integer(1),"accountRevision":.integer(capture.account.revision),"nativeAccountEpoch":.string(origin.nativeAccountEpoch),"viewEpoch":.string(origin.viewEpoch),"draftScope":.string(capture.draftScope),"credits":.object(["balance":.integer(capture.account.balance),"unlimited":.bool(false)]),"pendingAction":pending]
    }
    static func library(_ capture:SQLiteStoreCapture,origin:LocalOrigin,setup:LocalBackendFrontendSetup,pending:LocalJSONValue,canSave:Bool)throws->LocalJSONValue {
        var d=common(capture,origin:origin,pending:pending)
        let currentWeek=try capture.currentRecord.map{try LocalCalendarViews.currentWeek($0.world)}
        d["careers"] = .array(capture.account.careers.map{.object(["id":.string($0.careerID),"name":.string($0.name),"clubName":.string($0.clubName),"season":.integer($0.season),"displayedWeek":.integer($0.careerID == capture.account.currentCareerID ? Int64(currentWeek ?? Int($0.week)):$0.week),"careerBlobRevision":.integer($0.revision)])})
        d["currentCareerID"]=capture.account.currentCareerID.map(LocalJSONValue.string) ?? .null;d["setup"]=setup.value
        var enabled:Set<String>=[]
        if pending == .null {enabled.insert("createCareer");if capture.account.balance>0 && !capture.account.careers.isEmpty{enabled.insert("loadCareer")};if canSave{enabled.insert("currentSave")}}
        if capture.currentReference != nil {enabled.insert("resumeCurrent")}
        if pending["canFinish"] == .bool(true){enabled.insert("finishPending")}
        d["capabilities"]=capabilities(libraryCaps,enabled:enabled);return .object(d)
    }
    /// Only a genuinely Office-ready record uses the existing Snapshot surface in this first subset.
    /// Other actual continuations stay in a required-step Library, never relabelled Office.
    static func snapshot(_ capture:SQLiteStoreCapture,origin:LocalOrigin,catalogue:LocalCountryCatalogue,canSave:Bool)throws->LocalJSONValue {
        guard capture.account.pending==nil,let record=capture.currentRecord,let ref=capture.currentReference,record.continuation == .office else{throw LocalBackendFrontendFailure.projectionUnavailable}
        let football=try LocalPreparedFootballReads.football(world:record.world)
        guard let club=football["club"]?["club"],let divisions=football["divisions"]?["divisions"],let fixtures=football["fixtures"]?["fixtures"],let squad=football["squad"],let calendar=football["calendar"],let week=calendar["calendar"]?["week"]?.integer else{throw LocalBackendFrontendFailure.projectionUnavailable}
        var d=common(capture,origin:origin,pending:.null)
        d["careerBlobRevision"] = .integer(ref.revision)
        d["career"] = .object(["id":.string(record.careerID),"name":.string(record.name),"club_name":.string(ref.clubName),"season":.integer(ref.season),"game_week":.integer(week),"last_saved_at":.null,"save_mode":.string("current-only")])
        d["football"] = .object(["club":club,"squad":squad,"divisions":divisions,"fixtures":fixtures,"calendar":calendar])
        d["economy"]=try LocalPublicViews.economy(world:record.world);d["living"]=try LocalPublicViews.living(world:record.world,catalogue:catalogue)
        if var selection=record.selection?.object {
            selection.removeValue(forKey:"user_controlled");selection.removeValue(forKey:"compact_frames")
            d["selection"] = .object(selection)
        }else{d["selection"] = .null}
        d["presentation"] = .null;d["weekly"]=record.weekly ?? .null;d["continuation"] = .string(record.continuation.rawValue)
        d["capabilities"]=capabilities(careerCaps,enabled:canSave ? ["currentSave"]:[])
        return .object(d)
    }
}
