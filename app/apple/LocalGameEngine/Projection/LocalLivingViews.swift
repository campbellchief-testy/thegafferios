import Foundation

internal enum LocalLivingViews {
    static func project(_ world: LocalWorldState, catalogue: LocalCountryCatalogue) throws -> LocalJSONValue {
        let w = world.state, living = w["living"]!.object!, human = Int(w["human_club_key"]!.integer!), calendar = w["calendar"]!.object!
        var manager = living["manager"]!.object!, board = living["board"]!.object!, stadium = living["stadium"]!.object!, search = living["job_search"]!.object!
        manager["history"] = .array(LocalPublicViews.values(manager["history"]).map { value in var row = value.object!; row.removeValue(forKey:"board_grace_matches"); return .object(row) })
        let profile = board["chairman_profile"]?.object ?? [:]
        for key in ["chairman_profile","appointment_grace_matches","season_grace_through_match"] { board.removeValue(forKey:key) }
        board["chairman"] = .object(["name":.string(profile.matchString("chairman_name",default:"The Chairman")),"wealth":.string(profile.matchString("wealth",default:"Modest")),"attitude":.string(profile.matchString("attitude",default:"Balanced")),"patience":.integer(Int64(profile.matchInt("patience",default:50))),"ambition":.integer(Int64(profile.matchInt("ambition",default:50))),"youth_focus":.integer(Int64(profile.matchInt("youth_focus",default:50)))])
        let trials = LocalPublicViews.values(living["youth"]?["trialists"]).map { value -> LocalJSONValue in
            var publicValue = value.object!; let skills = LocalPlayerViews.skills(publicValue)
            for key in ["ability","attributes","assessment_seed","skill","skill_variant","potential","development_profile","talent_tag"] { publicValue.removeValue(forKey:key) }; publicValue["skills"] = skills; return .object(publicValue)
        }
        stadium["estimated_expansion_cost_minor_units"] = .integer(5000*85000)
        var vacancies = LocalPublicViews.values(living["vacancies"]).compactMap(\.object).filter{$0.matchString("status",default:"open") == "open"}.map{$0["club_name"]!}
        if let recovery = search["recovery_club_name"]?.string, vacancies.contains(.string(recovery)) { vacancies = [.string(recovery)]+vacancies.filter{$0 != .string(recovery)} }
        let owned = w["players"]!.array!.compactMap(\.object).filter{$0.matchInt("club_key") == human}, young = owned.filter{$0.matchInt("age") < 18}.count
        search["considering_moves"] = .bool(manager.matchString("status",default:"employed") == "unemployed" || search["not_considering_moves_season"] != calendar["season"])
        let retirement = calendar.matchInt("close_season_week") == 1 && (living["retirement_news"]?["club_name"] ?? .null) == (manager["club_name"] ?? .null) ? living["retirement_news"]?["players"] ?? .array([]) : .array([])
        let publicPool = LocalPublicViews.values(living["unemployed_managers"]).map { value -> LocalJSONValue in let p = value.object!; return .object(p.filter{["manager_id","name","ability","reputation","status","previous_club_name"].contains($0.key)}) }
        return .object(["manager":.object(manager),"board":.object(board),"development":development(world),"youth":.object(["trialists":.array(trials),"trialist_limit":.integer(10),"pending_review_count":.integer(Int64(trials.filter{$0["review_pending"] == .bool(true)}.count)),"under_18_limit":.integer(10),"under_18_count":.integer(Int64(young)),"senior_limit":.integer(25),"senior_count":.integer(Int64(owned.count-young))]),"stadium":.object(stadium),"ai_managers":.array(Array(LocalPublicViews.values(living["ai_managers"]).prefix(12))),"unemployed_managers":.array(publicPool),"manager_pressure":try pressure(world,catalogue:catalogue),"vacancies":.array(vacancies),"world_history":living["world_history"]!,"manager_news":living["manager_news"] ?? .array([]),"retirement_news":retirement,"narrative":living["narrative"] ?? .null,"job_search":.object(search),"season":calendar["season"]!,"week":calendar["week"]!,"stage":calendar["stage"]!,"close_season_week":.integer(Int64(calendar.matchInt("close_season_week"))),"expired_contracts":calendar["expired_contracts"] ?? .array([])])
    }
    private static func development(_ world: LocalWorldState) -> LocalJSONValue {
        let w = world.state, human = Int(w["human_club_key"]!.integer!), living = w["living"]!, season = w["calendar"]!["season"]!.integer!, owned = w["players"]!.array!.compactMap(\.object).filter{$0.matchInt("club_key") == human}
        let byKey = Dictionary(uniqueKeysWithValues:owned.map{($0.matchInt("player_key"),$0)})
        var candidates: [LocalJSONValue] = [], plans: [LocalJSONValue] = []
        if living["manager"]?.object?.matchString("status",default:"employed") == "employed" {
            candidates = owned.filter{$0.matchInt("age") <= 23}.map{.object(["player_key":$0["player_key"]!,"name":$0["name"]!,"position":$0["position"]!])}
            for value in LocalPublicViews.values(living["development_plans"]) {
                let p = value.object!; guard let player = byKey[p.matchInt("player_key")], p.matchInt("club_key") == human else { continue }
                plans.append(.object(["player_key":.integer(Int64(p.matchInt("player_key"))),"name":player["name"]!,"role":p["role"]!,"season":.integer(Int64(p.matchInt("season"))),"minutes":.integer(Int64(p.matchInt("minutes"))),"minutes_goal":.integer(Int64(p.matchInt("minutes_goal"))),"completed":.bool(Int64(p.matchInt("season")) < season),"target_met":.bool(p.matchInt("minutes") >= p.matchInt("minutes_goal")),"feedback":p["feedback"]!,"baseline_skill":player.matchInt("age") >= 18 ? p["baseline_skill"]! : .null,"current_skill":player.matchInt("age") >= 18 ? player["skill"]! : .null]))
            }
        }
        return .object(["candidates":.array(candidates),"plans":.array(plans),"role_options":.array(LocalWorldPlayers.positions.map(LocalJSONValue.string))])
    }
    private static func pressure(_ original: LocalWorldState, catalogue: LocalCountryCatalogue) throws -> LocalJSONValue {
        var copy = LocalLivingCareer(world:original,catalogue:catalogue); try copy.ensure()
        let world = try copy.snapshot(), w = world.state, clubs = w["clubs"]!.array!.compactMap(\.object), fixtures = w["fixtures"]!.array!
        var rows: [(value:[String:LocalJSONValue],score:Int,streak:Int,gap:Int)] = []
        for value in LocalPublicViews.values(w["living"]?["ai_managers"]) {
            let m = value.object!; guard m.matchString("status",default:"employed") == "employed", let club = clubs.first(where:{$0["name"] == m["club_name"]}) else { continue }
            let key = club.matchInt("club_key"), table = LocalClubRecordViews.indexed(w["tables"],key)?.object ?? [:]
            guard table.matchInt("played") >= 4 else { continue }
            let position = table.matchInt("rank",default:1), expected = copy.expectedRank(key), gap = max(0,position-expected)
            let played = fixtures.enumerated().filter { _,f in f["competition"] == club["division"] && f["home_goals"] != .null && (f["home_club_key"] == .integer(Int64(key)) || f["away_club_key"] == .integer(Int64(key))) }.sorted { a,b in let l = a.element["date"]!.string!, r = b.element["date"]!.string!; if l != r { return l > r }; let lr = a.element["round"]!.integer!, rr = b.element["round"]!.integer!; return lr == rr ? a.offset < b.offset : lr > rr }
            var streak = 0
            for (_,f) in played { let home = f["home_club_key"] == .integer(Int64(key)), own = (home ? f["home_goals"] : f["away_goals"])!.integer!, against = (home ? f["away_goals"] : f["home_goals"])!.integer!; if own >= against { break }; streak += 1 }
            if streak < 2 && gap < 3 { continue }; let score = streak*4+gap*2
            rows.append((["name":m["name"]!,"club_name":club["name"]!,"division":club["division"]!,"position":.integer(Int64(position)),"expected_position":.integer(Int64(expected)),"losing_streak":.integer(Int64(streak)),"pressure":.string(score >= 18 ? "Severe" : score >= 10 ? "High" : "Building")],score,streak,position-expected))
        }
        rows.sort { a,b in if a.score != b.score { return a.score > b.score }; if a.streak != b.streak { return a.streak > b.streak }; if a.gap != b.gap { return a.gap > b.gap }; return a.value["club_name"]!.string!.utf8.lexicographicallyPrecedes(b.value["club_name"]!.string!.utf8) }
        return .array(rows.prefix(10).map{.object($0.value)})
    }
}
