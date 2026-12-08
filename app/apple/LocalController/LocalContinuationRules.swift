import Foundation

/// First local loop only. Source clocks and actual queues, never UI/news counters, authorize progression.
public enum LocalContinuationRules {
    public static func offerKeys(_ world: LocalWorldState) throws -> [String] {
        guard let offers = world.state["economy"]?["incoming_offers"]?.array else {
            if world.state["economy"] == nil || world.state["economy"] == .null { return [] }
            throw LocalControllerFailure.malformedRecord
        }
        var seen = Set<String>(), result:[String] = []
        for row in offers {
            guard let key = row["offer_key"]?.string, LocalAcademyDecisions.validKey(key), seen.insert(key).inserted, let status = row["status"]?.string else { throw LocalControllerFailure.malformedRecord }
            if let reviewed = row["reviewed"] { guard case .bool = reviewed else { throw LocalControllerFailure.malformedRecord } }
            if status == "pending", row["reviewed"] != .bool(true) { result.append(key) }
        }
        guard result.count <= 10 else { throw LocalControllerFailure.unsupportedProgression }
        return result
    }
    public static func requiresChoices(_ world: LocalWorldState) throws -> Bool {
        guard let human = world.state["human_club_key"]?.integer, let players = world.state["players"]?.array, let tick = world.state["calendar"]?["contract_tick"]?.integer else { throw LocalControllerFailure.malformedRecord }
        var pending = false
        for p in players where p["club_key"]?.integer == human {
            guard let age = p["age"]?.integer, age >= 0, let expiry = p["contract"]?["expires_tick"]?.integer, expiry >= 0 else { throw LocalControllerFailure.malformedRecord }
            if age >= 18 && expiry <= tick { pending = true }
        }
        if let trialists = world.state["living"]?["youth"]?["trialists"]?.array {
            for t in trialists { guard case .bool(let review)? = t["review_pending"] else { throw LocalControllerFailure.malformedRecord }; pending = pending || review }
        } else if world.state["living"] != nil { throw LocalControllerFailure.malformedRecord }
        return try !offerKeys(world).isEmpty || pending
    }
    static func validate(_ record: LocalCareerRecord) throws {
        try LocalPublicViews.validate(record.world)
        let w = record.world.state
        guard let calendar = w["calendar"]?.object, let tick = calendar["tick"]?.integer, let contract = calendar["contract_tick"]?.integer, tick >= 0, contract >= 0 else { throw LocalControllerFailure.malformedRecord }
        guard calendar["season"] == .integer(1), calendar["stage"] == .string("pre-season"),
              let human = w["human_club_key"]?.integer, calendar["friendly_club_key"] == .integer(human),
              let clubs = w["clubs"]?.array, let opponents = calendar["friendly_opponents"]?.array,
              let away = opponents.first?.integer, away >= 0, away < clubs.count, away != human,
              let firstDate = w["fixtures"]?.array?.first?["date"]?.string else { throw LocalControllerFailure.malformedRecord }
        if let living = w["living"], living != .null { guard living["manager"]?["status"] == .string("employed") else { throw LocalControllerFailure.malformedRecord } }
        if record.report == nil {
            let reports = calendar["friendly_match_reports"]
            guard record.compact == nil, record.weekly == nil, record.selection == nil, record.continuation == .office,
                  tick == 0, contract == 0, (w["managed_matches_played"] == nil || w["managed_matches_played"] == .null || w["managed_matches_played"] == .integer(0)),
                  calendar["friendly_results"]?.array?.isEmpty == true, reports == nil || reports == .null || reports?.array?.isEmpty == true,
                  w["economy"]?["market_tick"] == .integer(0) else { throw LocalControllerFailure.malformedRecord }
            return
        }
        guard let report = record.report, let compact = record.compact, record.selection != nil,
              report["fixture_index"] == .integer(-4), compact["fixture_index"] == .integer(-4),
              report["home_goals"] == compact["home_goals"], report["away_goals"] == compact["away_goals"],
              let results = calendar["friendly_results"]?.array, results.count == 1,
              results[0]["home_goals"] == report["home_goals"], results[0]["away_goals"] == report["away_goals"],
              tick == 1, contract == 1, w["managed_matches_played"] == .integer(1),
              w["living"]?["manager"]?["status"] == .string("employed") else { throw LocalControllerFailure.malformedRecord }
        let expectedDate = try LocalCalendarViews.shift(firstDate,days:-28)
        guard report["competition_round"] == .integer(1), report["competition"] == .string("Pre-season friendly"), report["fixture_date"] == .string(expectedDate),
              report["home_club"] == clubs[Int(human)]["name"], report["away_club"] == clubs[Int(away)]["name"],
              calendar["friendly_results"]?.array?[0]["home_club_key"] == .integer(human), calendar["friendly_results"]?.array?[0]["away_club_key"] == .integer(away),
              let retained = calendar["friendly_match_reports"]?.array, retained.count == 1 else { throw LocalControllerFailure.malformedRecord }
        for key in ["fixture_index","fixture_date","competition","competition_round","home_club","away_club","home_goals","away_goals","final_seed"] {
            guard let value = compact[key], retained[0][key] == value, report[key] == value else { throw LocalControllerFailure.malformedRecord }
        }
        let selected = try LocalGameAction.selection(record.selection!)
        guard compact["live_management"]?["lineup"] == .array(selected.starting.map{.integer(Int64($0))}),
              compact["live_management"]?["bench"] == .array(selected.bench.map{.integer(Int64($0))}),
              compact["live_management"]?["formation"] == .string(selected.formation) else { throw LocalControllerFailure.malformedRecord }
        if let weekly = record.weekly {
            guard w["economy"]?["market_tick"] == .integer(1), weekly["market_tick"] == .integer(1),
                  [.weeklyPresentation,.requiredChoices,.office].contains(record.continuation) else { throw LocalControllerFailure.malformedRecord }
            let pending = try requiresChoices(record.world)
            if record.continuation == .requiredChoices { guard pending else { throw LocalControllerFailure.malformedRecord } }
            if record.continuation == .office { guard !pending else { throw LocalControllerFailure.malformedRecord } }
        } else {
            guard [.matchPresentation,.weeklyDue].contains(record.continuation), (w["economy"]?["market_tick"]?.integer ?? 0) == 0 else { throw LocalControllerFailure.malformedRecord }
        }
    }
    static func replacing(_ old: LocalCareerRecord, world: LocalWorldState, continuation: LocalCareerContinuation, weekly: LocalJSONValue? = nil) throws -> LocalCareerRecord {
        try LocalCareerRecord(careerID:old.careerID,name:old.name,world:world,selection:old.selection,report:old.report,compact:old.compact,weekly:weekly ?? old.weekly,continuation:continuation)
    }
    static func compute(action: LocalGameAction, source: LocalCareerRecord?, careerID:String, parameters:LocalJSONValue, factory:LocalWorldFactory, catalogue:LocalCountryCatalogue) throws -> LocalCareerRecord {
        if case let .create(name,club,country) = action {
            guard source == nil, let seed = parameters["seed"]?.integer, catalogue.playableNames.contains(country) else { throw LocalControllerFailure.invalidInput }
            let world = try factory.create(baseSeed:seed,humanClubName:club,country:country)
            let result = try LocalCareerRecord(careerID:careerID,name:name,world:world); try validate(result); return result
        }
        guard let old = source, old.careerID == careerID else { throw LocalControllerFailure.invalidInput }; try validate(old)
        let result: LocalCareerRecord
        switch action {
        case let .play(selection,mode):
            guard old.continuation == .office, old.report == nil, try !requiresChoices(old.world) else { throw LocalControllerFailure.unsupportedProgression }
            let played = try LocalFirstFriendly.play(world:old.world,selection:selection,mode:mode,catalogue:catalogue)
            result = try LocalCareerRecord(careerID:careerID,name:old.name,world:played.world,selection:LocalGameAction.selectionJSON(selection),report:played.report,compact:played.compact,continuation:.matchPresentation)
        case .weekly:
            guard [.matchPresentation,.weeklyDue].contains(old.continuation), old.weekly == nil else { throw LocalControllerFailure.unsupportedProgression }
            var world = old.world; let weekly = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            result = try replacing(old,world:world,continuation:.weeklyPresentation,weekly:weekly)
        case .acknowledgeWeekly:
            guard old.continuation == .weeklyPresentation else { throw LocalControllerFailure.unsupportedProgression }
            result = try replacing(old,world:old.world,continuation:requiresChoices(old.world) ? .requiredChoices : .office)
        case .saveCurrent: result = old
        case .reviewOffers:
            guard old.continuation == .office || old.continuation == .requiredChoices else { throw LocalControllerFailure.unsupportedProgression }
            let keys = try offerKeys(old.world)
            guard !keys.isEmpty, parameters["offerKeys"] == .array(keys.map(LocalJSONValue.string)) else { throw LocalControllerFailure.invalidInput }
            let reviewed = try LocalOfferReview.keepOpen(world:old.world,offerKeys:keys)
            result = try replacing(old,world:reviewed,continuation:old.weekly == nil ? .office : requiresChoices(reviewed) ? .requiredChoices : .office)
        default:
            guard old.continuation == .requiredChoices || old.continuation == .office, old.weekly != nil else { throw LocalControllerFailure.unsupportedProgression }
            let world: LocalWorldState
            switch action {
            case let .renew(k,w,y,f): world = try LocalContractDecisions.renewExpired(world:old.world,playerKey:k,weeklyWage:w,years:y,signingFee:f)
            case let .releasePlayer(k): world = try LocalContractDecisions.releaseExpired(world:old.world,playerKey:k)
            case let .signTrialist(k): world = try LocalAcademyDecisions.signYouth(world:old.world,trialistKey:k,catalogue:catalogue)
            case let .retainTrialist(k): world = try LocalAcademyDecisions.continueTrial(world:old.world,trialistKey:k,catalogue:catalogue)
            case let .releaseTrialist(k): world = try LocalAcademyDecisions.releaseTrial(world:old.world,trialistKey:k,catalogue:catalogue)
            default: throw LocalControllerFailure.invalidInput
            }
            result = try replacing(old,world:world,continuation:requiresChoices(world) ? .requiredChoices : .office)
        }
        try validate(result); return result
    }
}
