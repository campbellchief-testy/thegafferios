import Foundation

/// Native canonical value model. Client/host wire decoding is frozen separately.
public enum LocalSnapshotAssembler {
    static func expiredAdultKeys(_ world:LocalWorldState) throws -> [Int64] {
        guard let human = world.state["human_club_key"]?.integer, let tick = world.state["calendar"]?["contract_tick"]?.integer, let players = world.state["players"]?.array else { throw LocalControllerFailure.malformedRecord }
        return players.filter{$0["club_key"]?.integer == human && ($0["age"]?.integer ?? -1) >= 18 && ($0["contract"]?["expires_tick"]?.integer ?? Int64.max) <= tick}.compactMap{$0["player_key"]?.integer}
    }

    static func safe(_ value:LocalJSONValue) throws {
        switch value {
        case let .integer(n): guard (-LocalStoreCodec.maximumRevision...LocalStoreCodec.maximumRevision).contains(n) else { throw LocalControllerFailure.invalidInput }
        case let .object(o): for v in o.values { try safe(v) }
        case let .array(a): for v in a { try safe(v) }
        case let .number(d): guard d.isFinite else { throw LocalControllerFailure.invalidInput }
        default: break
        }
    }
    static func literal(_ action:LocalStoredAction) -> String {
        switch action {
        case .createCareer:return "createLocalCareer"
        case .playFirstFriendly:return "playLocalFirstFriendly"
        case .playNextFriendly:return "playLocalNextFriendly"
        case .processWeekly:return "processLocalWeekly"
        case .acknowledgeWeekly:return "acknowledgeLocalWeekly"
        case .renewPlayer:return "renewLocalExpiredPlayer"
        case .releasePlayer:return "releaseLocalExpiredPlayer"
        case .signTrialist:return "signLocalTrialist"
        case .retainTrialist:return "retainLocalTrialist"
        case .releaseTrialist:return "releaseLocalTrialist"
        case .reviewOffers:return "keepLocalOffersOpen"
        case .saveCareer:return "saveLocalCareer"
        }
    }
    static func pending(_ capture:LocalStoreCapture,binding:LocalRuleBinding) -> LocalJSONValue {
        guard let p = capture.account.pending else { return .null }
        let compatible = p.input["compatibility"] == binding.json
        return .object(["action":.string(literal(p.action)),"compatibility":.string(compatible ? "compatible" : "incompatible"),"canFinish":.bool(compatible)])
    }
    static func common(_ capture:LocalStoreCapture,origin:LocalOrigin,binding:LocalRuleBinding) -> [String:LocalJSONValue] {
        ["schemaVersion":.integer(1),"accountRevision":.integer(capture.account.revision),"nativeAccountEpoch":.string(origin.nativeAccountEpoch),"viewEpoch":.string(origin.viewEpoch),"draftScope":.string(capture.draftScope),"credits":.object(["balance":.integer(capture.account.balance),"unlimited":.bool(false)]),"pendingAction":pending(capture,binding:binding)]
    }
    static func countryOptionID(_ country:LocalCountryCatalogue.Country) -> String {
        GameDataBundle.hash(Data(("local-country:v1|"+LocalCountryCatalogue.sha256+"|"+country.code).utf8))
    }
    public static func library(_ capture:LocalStoreCapture, origin:LocalOrigin, bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) throws -> LocalJSONValue {
        var value = common(capture,origin:origin,binding:binding)
        let currentWeek = try capture.currentRecord.map{try LocalCalendarViews.currentWeek($0.world)}
        value["careers"] = .array(capture.account.careers.map{.object(["id":.string($0.careerID),"name":.string($0.name),"clubName":.string($0.clubName),"season":.integer($0.season),"displayedWeek":.integer($0.careerID == capture.account.currentCareerID ? Int64(currentWeek ?? Int($0.week)) : $0.week),"careerBlobRevision":.integer($0.revision)])})
        value["currentCareerID"] = capture.account.currentCareerID.map(LocalJSONValue.string) ?? .null
        // Opaque option IDs are resolved only by the future native bridge, not factory row selectors.
        var clubs:[LocalJSONValue] = [.object(["optionID":.string("custom"),"label":.string("Custom club"),"division":.string(GameDataBundle.divisionOrder[0]),"countryOptionID":.null,"playable":.bool(true),"kind":.string("customName")])]
        for division in GameDataBundle.divisionOrder {
            for name in bundle.value["clubs"]?[division]?.array ?? [] {
                guard let source = name.string else { throw LocalControllerFailure.invalidInput }
                let label = bundle.value["club_metadata"]?[source]?["admin_name"]?.string ?? source
                guard let countryName = bundle.value["club_metadata"]?[source]?["country"]?.string else { throw LocalControllerFailure.invalidInput }
                let matching = catalogue.countries.filter{$0.playable && $0.name == countryName}
                guard matching.count == 1 else { throw LocalControllerFailure.invalidInput }
                let countryID = countryOptionID(matching[0])
                clubs.append(.object(["optionID":.string(GameDataBundle.hash(Data(("local-club:v1|"+GameDataBundle.sha256+"|"+source).utf8))),"label":.string(label),"division":.string(division),"countryOptionID":.string(countryID),"playable":.bool(true),"kind":.string("club")]))
            }
        }
        value["setup"] = .object(["clubOptions":.array(clubs),"countryOptions":.array(catalogue.countries.map{.object(["optionID":.string(countryOptionID($0)),"label":.string($0.name),"code":.string($0.code),"playable":.bool($0.playable)])})])
        let available = capture.account.pending == nil
        value["capabilities"] = .object(["createCareer":.bool(available),"loadCareer":.bool(available && capture.account.balance > 0 && !capture.account.careers.isEmpty),"resumeCurrent":.bool(capture.currentReference != nil),"finishPending":.bool(pending(capture,binding:binding)["canFinish"] == .bool(true)),"currentSave":.bool(available && capture.currentReference != nil),"namedSaveSlots":.bool(false),"deleteCareer":.bool(false)])
        let result = LocalJSONValue.object(value); try safe(result); return result
    }
    static func presentation(_ record:LocalCareerRecord) throws -> LocalJSONValue {
        guard record.continuation == .matchPresentation || record.continuation == .weeklyDue else { return .null }
        guard let report = record.report else { throw LocalControllerFailure.malformedRecord }
        return .object(["kind":.string("full"),"report":report])
    }
    public static func snapshot(_ capture:LocalStoreCapture,origin:LocalOrigin,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding) throws -> LocalJSONValue {
        guard capture.account.pending == nil, let record = capture.currentRecord, let ref = capture.currentReference else { throw LocalStoreFailure.pendingCommand }
        try LocalContinuationRules.validate(record)
        let data = try LocalPublicViews.football(world:record.world,catalogue:catalogue)
        guard let club = data["club"]?["club"], let divisions = data["divisions"]?["divisions"], let fixtures = data["fixtures"]?["fixtures"], let squad = data["squad"], let calendar = data["calendar"], let week = calendar["calendar"]?["week"]?.integer else { throw LocalControllerFailure.malformedRecord }
        var value = common(capture,origin:origin,binding:binding)
        value["careerBlobRevision"] = .integer(ref.revision)
        value["career"] = .object(["id":.string(record.careerID),"name":.string(record.name),"club_name":.string(ref.clubName),"season":.integer(ref.season),"game_week":.integer(week),"last_saved_at":.null,"save_mode":.string("current-only")])
        value["football"] = .object(["club":club,"squad":squad,"divisions":divisions,"fixtures":fixtures,"calendar":calendar])
        value["economy"] = try LocalPublicViews.economy(world:record.world)
        value["living"] = try LocalPublicViews.living(world:record.world,catalogue:catalogue)
        value["selection"] = record.selection ?? .null
        value["presentation"] = try presentation(record)
        value["weekly"] = record.weekly ?? .null; value["continuation"] = .string(record.continuation.rawValue)
        let requiredChoices = try LocalContinuationRules.requiresChoices(record.world)
        let completed = record.world.state["calendar"]?["friendly_results"]?.array?.count ?? 0
        let ready = record.continuation == .office && !requiredChoices
        let fresh = completed == 0 && record.report == nil && ready
        let next = (1...3).contains(completed) && record.weekly != nil && ready
        let choicePhase = record.continuation == .requiredChoices || record.continuation == .office
        let adultKeys = try expiredAdultKeys(record.world)
        let trials = record.world.state["living"]?["youth"]?["trialists"]?.array ?? []
        let pendingTrials = trials.filter{$0["review_pending"] == .bool(true)}
        let offers = try LocalContinuationRules.offerKeys(record.world)
        value["capabilities"] = .object(["teamAdvice":.bool(ready && completed < 4),"playFirstFriendly":.bool(fresh),"playNextFriendly":.bool(next),"processWeekly":.bool(record.continuation == .matchPresentation || record.continuation == .weeklyDue),"acknowledgeWeekly":.bool(record.continuation == .weeklyPresentation),"renewExpiredPlayer":.bool(choicePhase && record.weekly != nil && !adultKeys.isEmpty),"releaseExpiredPlayer":.bool(choicePhase && record.weekly != nil && !adultKeys.isEmpty),"signTrialist":.bool(choicePhase && record.weekly != nil && !pendingTrials.isEmpty),"retainTrialist":.bool(choicePhase && record.weekly != nil && pendingTrials.contains{($0["trial_matches_remaining"]?.integer ?? 0) > 0}),"releaseTrialist":.bool(choicePhase && record.weekly != nil && !pendingTrials.isEmpty),"keepOffersOpen":.bool(choicePhase && !offers.isEmpty),"currentSave":.bool(true),"finishPending":.bool(false),"namedSaveSlots":.bool(false),"deleteCareer":.bool(false)])

        let result = LocalJSONValue.object(value); try safe(result); return result
    }
}
