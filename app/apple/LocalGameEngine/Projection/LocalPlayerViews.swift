import Foundation

/// Actual shared player-facing calculations; private attributes/ability are not a UI model.
internal enum LocalPlayerViews {
    static func reserve(_ player: [String:LocalJSONValue]) -> Bool { player["squad_status"] == .string("reserve") }
    static func counts(_ world: LocalWorldState, clubKey: Int? = nil) -> (main: Int, reserve: Int, total: Int) {
        let key = clubKey ?? Int(world.state["human_club_key"]!.integer!)
        let players = world.state["players"]!.array!.compactMap(\.object).filter{$0.matchInt("club_key") == key}
        let reserved = players.filter(reserve).count; return (players.count-reserved,reserved,players.count)
    }
    static func confidence(_ value: Int) -> String { value >= 230 ? "Over-confident" : value >= 205 ? "Flying" : value >= 160 ? "Confident" : value >= 115 ? "Steady" : value >= 75 ? "Low" : "Depressed" }
    static func skills(_ player: [String:LocalJSONValue]) -> LocalJSONValue { .object(LocalMatchSkills.profile(player).mapValues(LocalJSONValue.string)) }
    static func statistics(_ world: LocalWorldState, player: [String:LocalJSONValue]) -> LocalJSONValue {
        let key = player.matchInt("player_key"), values = LocalEconomyState.indexed(world.state["season_statistics"]?["players"],key)?.object ?? [:]
        var result: [String:LocalJSONValue] = [:]
        for field in ["appearances","substitute_appearances","goals","assists","yellow_cards","red_cards"] { result[field] = .integer(Int64(values.matchInt(field))) }
        if player["position"] == .string("Goalkeeper") { result["goals_conceded"] = .integer(Int64(values.matchInt("goals_conceded"))) }
        if values.matchInt("appearances") > 0, let rating = values["rating_total_tenths"]?.integer { result["average_rating_tenths"] = .integer(Int64(LocalPHPNumber.round(Double(rating)/Double(values.matchInt("appearances"))))) }
        result["recent_performance_ratings"] = .array((values["performance_ratings"]?.array ?? []).suffix(4).map { value in let r = value.object!; return .object(["fixture_index":.integer(Int64(r.matchInt("fixture_index"))),"rating_tenths":.integer(Int64(r.matchInt("rating_tenths")))]) })
        return .object(result)
    }
    static func scout(_ player: [String:LocalJSONValue], uncertainPotential: Bool = false) -> LocalJSONValue {
        let ability = player.matchInt("ability"), potential = max(ability,player.matchInt("potential",default:ability)), age = player.matchInt("age",default:25), skill = player.matchString("skill",default:LocalWorldPlayers.skill(ability))
        if age < 18 { return .object(["current_ability":.string(skill),"potential_ability":.null,"trend":.null,"summary":.string("This player is still developing and it is too early to make a reliable long-term assessment.")]) }
        var projected = age <= 23 ? potential : age <= 26 ? min(potential,ability+25) : age <= 29 ? ability : age <= 32 ? max(0,ability-15) : max(0,ability-25)
        var reported = LocalWorldPlayers.skill(projected)
        let seed = player.matchInt("assessment_seed",default:LocalWorldClubRules.crc(player.matchString("name",default:"player")))
        if uncertainPotential && seed&1 == 1 {
            let labels = ["Ace","Supremo","Superb","Excellent","Very good","Good","Not bad","Bad","Terrible","None"], floors = [230,205,180,155,130,105,80,55,25,0]
            let index = min(9,(labels.firstIndex(of:reported) ?? 9)+1); reported = labels[index]; projected = floors[index]
        }
        let trend = projected >= ability+10 ? "Up" : projected <= ability-10 ? "Down" : "Stable"
        func assessment(_ rating: Int) -> String { rating >= 230 ? "exceptional" : rating >= 205 ? "outstanding" : rating >= 180 ? "excellent" : rating >= 155 ? "very strong" : rating >= 130 ? "good" : rating >= 105 ? "useful" : rating >= 80 ? "limited" : "modest" }
        let current = assessment(ability), future = assessment(projected), summary: String
        if trend == "Down" { summary = age >= 33 ? "This is an experienced veteran currently assessed as \(current), although his best days may be behind him." : "This player is currently assessed as \(current), but the scout expects his influence to decline." }
        else if trend == "Up" { summary = "This player is currently assessed as \(current) and has \(future) potential." }
        else { summary = age >= 30 ? "This experienced player is currently assessed as \(current) and should remain dependable in the short term." : "This player is assessed as \(current) and expected to remain around his present level." }
        return .object(["current_ability":.string(skill),"potential_ability":.string(reported),"trend":.string(trend),"summary":.string(summary)])
    }
}
