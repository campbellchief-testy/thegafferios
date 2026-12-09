import Foundation

/// Four pre-season friendlies only. Source clocks and actual queues, never UI/news counters, authorize progression.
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
        guard let calendar = w["calendar"]?.object, let tick = calendar["tick"]?.integer, let contract = calendar["contract_tick"]?.integer,
              calendar["season"] == .integer(1), calendar["stage"] == .string("pre-season"),
              let human = w["human_club_key"]?.integer, calendar["friendly_club_key"] == .integer(human),
              let clubs = w["clubs"]?.array, human >= 0, human < Int64(clubs.count),
              let opponents = calendar["friendly_opponents"]?.array, opponents.count == 4,
              let results = calendar["friendly_results"]?.array, (0...4).contains(results.count),
              let fixtures = w["fixtures"]?.array, let firstDate = fixtures.first?["date"]?.string,
              !fixtures.contains(where:{$0["home_goals"] != .null || $0["away_goals"] != .null}) else { throw LocalControllerFailure.malformedRecord }
        for v in opponents { guard let key = v.integer, key >= 0, key < Int64(clubs.count), key != human else { throw LocalControllerFailure.malformedRecord } }
        if let living = w["living"], living != .null { guard living["manager"]?["status"] == .string("employed") else { throw LocalControllerFailure.malformedRecord } }
        let n = results.count
        if n == 0 {
            let reports = calendar["friendly_match_reports"]
            guard record.report == nil, record.compact == nil, record.weekly == nil, record.selection == nil, record.continuation == .office,
                  tick == 0, contract == 0, (w["managed_matches_played"] == nil || w["managed_matches_played"] == .null || w["managed_matches_played"] == .integer(0)),
                  reports == nil || reports == .null || reports?.array?.isEmpty == true,
                  w["economy"]?["market_tick"] == .integer(0) else { throw LocalControllerFailure.malformedRecord }
            return
        }
        guard let report = record.report, let compact = record.compact, let selectedJSON = record.selection,
              tick == Int64(n), contract == Int64(n), w["managed_matches_played"] == .integer(Int64(n)),
              w["living"]?["manager"]?["status"] == .string("employed"),
              let retained = calendar["friendly_match_reports"]?.array, retained.count == n,
              retained[n-1] == compact else { throw LocalControllerFailure.malformedRecord }
        // Structural validation and exact retained bytes; not a claim of external history authentication.
        for i in 0..<n {
            let home = i%2 == 0 ? human : opponents[i].integer!, away = i%2 == 0 ? opponents[i].integer! : human
            let row = results[i], saved = retained[i]
            guard let fields = row.object, Set(fields.keys) == ["home_club_key","away_club_key","home_goals","away_goals"],
                  row["home_club_key"] == .integer(home), row["away_club_key"] == .integer(away),
                  let hg = row["home_goals"]?.integer, hg >= 0, let ag = row["away_goals"]?.integer, ag >= 0,
                  saved["home_club"] == clubs[Int(home)]["name"], saved["away_club"] == clubs[Int(away)]["name"],
                  saved["home_goals"] == .integer(hg), saved["away_goals"] == .integer(ag),
                  saved["fixture_index"] == .integer(Int64(i-4)), saved["competition_round"] == .integer(Int64(i+1)),
                  saved["competition"] == .string("Pre-season friendly"), saved["fixture_date"] == .string(try LocalCalendarViews.shift(firstDate,days:-(4-i)*7)),
                  saved["report_version"] == .integer(2), saved["frames"] == nil,
                  saved["timeline"]?.array != nil, saved["ratings"]?.array != nil,
                  let finalSeed = saved["final_seed"]?.integer, (0...65535).contains(finalSeed),
                  saved["live_management"]?["side"] == .string(i%2 == 0 ? "home" : "away"),
                  saved["live_management"]?["season"] == .integer(1), saved["live_management"]?["lineup"]?.array?.count == 11,
                  saved["live_management"]?["bench"]?.array != nil else { throw LocalControllerFailure.malformedRecord }
        }
        for key in ["fixture_index","fixture_date","competition","competition_round","home_club","away_club","home_goals","away_goals","final_seed"] {
            guard let v = compact[key], report[key] == v else { throw LocalControllerFailure.malformedRecord }
        }
        let selected = try LocalGameAction.selection(selectedJSON), side = n%2 == 1 ? "home" : "away"
        guard compact["live_management"]?["lineup"] == .array(selected.starting.map{.integer(Int64($0))}),
              compact["live_management"]?["bench"] == .array(selected.bench.map{.integer(Int64($0))}),
              compact["live_management"]?["formation"] == .string(selected.formation),
              compact["live_management"]?["tactics"] == .object(selected.tactics.mapValues(LocalJSONValue.string)),
              report["formations"]?[side] == .string(selected.formation),
              report["tactics"]?[side] == .object(selected.tactics.mapValues(LocalJSONValue.string)),
              report["lineups"]?[side]?.array?.count == 11, !(report["frames"]?.array?.isEmpty ?? true) else { throw LocalControllerFailure.malformedRecord }
        if let weekly = record.weekly {
            let keys:Set<String> = ["market_tick","opening_balance","closing_balance","weekly_payroll_minor_units","entries","computer_transfers","transfer_budget_minor_units","wage_budget_minor_units","wage_variance_minor_units","chairman_warning"]
            guard let values = weekly.object, Set(values.keys) == keys,
                  ["market_tick","opening_balance","closing_balance","weekly_payroll_minor_units","transfer_budget_minor_units","wage_budget_minor_units","wage_variance_minor_units"].allSatisfy({values[$0]?.integer != nil}),
                  weekly["entries"]?.array != nil, weekly["computer_transfers"]?.array != nil,
                  w["economy"]?["market_tick"] == .integer(Int64(n)), weekly["market_tick"] == .integer(Int64(n)),
                  [.weeklyPresentation,.requiredChoices,.office].contains(record.continuation) else { throw LocalControllerFailure.malformedRecord }
            let pending = try requiresChoices(record.world)
            if record.continuation == .requiredChoices { guard pending else { throw LocalControllerFailure.malformedRecord } }
            if record.continuation == .office { guard !pending else { throw LocalControllerFailure.malformedRecord } }
        } else {
            guard [.matchPresentation,.weeklyDue].contains(record.continuation), w["economy"]?["market_tick"] == .integer(Int64(n-1)) else { throw LocalControllerFailure.malformedRecord }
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
        case let .playNext(index,selection,mode):
            let completed = old.world.state["calendar"]!["friendly_results"]!.array!.count
            guard old.continuation == .office, old.weekly != nil, (1...3).contains(completed), index == completed-4,
                  try !requiresChoices(old.world) else { throw LocalControllerFailure.unsupportedProgression }
            let played = try LocalNextFriendly.play(world:old.world,fixtureIndex:index,selection:selection,mode:mode,catalogue:catalogue)
            // A new source interval must not inherit the previous report's acknowledged financial result.
            result = try LocalCareerRecord(careerID:careerID,name:old.name,world:played.world,selection:LocalGameAction.selectionJSON(selection),report:played.report,compact:played.compact,weekly:nil,continuation:.matchPresentation)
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
