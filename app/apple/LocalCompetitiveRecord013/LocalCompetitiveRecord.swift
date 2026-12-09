import Foundation

/// Records one supplied private competitive result. Successful repeats count again, as in PHP.
public enum LocalCompetitiveRecord {
    public enum Failure: Error { case malformedInput }
    private typealias S = LocalCompetitiveRecordSupport
    public static func record(world input: LocalWorldState, fixtureIndex: Int, result: LocalJSONValue, rankTables: Bool = true) throws -> LocalWorldState {
        var world = try S.fields(input.state)
        let fixtures = try S.rows(world["fixtures"]), originalPlayers = try S.rows(world["players"])
        guard fixtures.indices.contains(fixtureIndex), let result = result.object else { throw Failure.malformedInput }
        let fixture = fixtures[fixtureIndex], home = try S.integer(fixture["home_club_key"]), away = try S.integer(fixture["away_club_key"])
        let homeGoals = try S.integer(result["home_goals"]), awayGoals = try S.integer(result["away_goals"]), human = try S.integer(world["human_club_key"])
        guard home != away, homeGoals >= 0, awayGoals >= 0 else { throw Failure.malformedInput }
        var original: [Int:LocalJSONValue] = [:]
        for player in originalPlayers {
            let key = try S.integer(player["player_key"])
            guard original[key] == nil else { throw Failure.malformedInput }; original[key] = player
        }
        try S.records(&world,home:home,away:away,homeGoals:homeGoals,awayGoals:awayGoals)
        try S.confidence(&world,home:home,away:away,homeGoals:homeGoals,awayGoals:awayGoals,result:result)
        var players = try S.rows(world["players"]), statistics = try S.fields(world["season_statistics"])
        var playerStats = statistics["players"] ?? .array([]), clubStats = statistics["clubs"] ?? .array([])
        var indexes: [Int:Int] = [:]
        for index in players.indices {
            var player = try S.fields(players[index]); indexes[try S.integer(player["player_key"])] = index
            if [home,away].contains(try S.integer(player["club_key"])) {
                player["suspension_matches"] = S.number(max(0,player.matchInt("suspension_matches")-1)); players[index] = .object(player)
            }
        }
        for card in try S.rows(result["cards"]) {
            let key = try S.integer(card["player_key"])
            guard let index = indexes[key] else { throw Failure.malformedInput }
            var player = try S.fields(players[index]), row = try S.fields(S.at(playerStats,key))
            let secondYellow = card["card_reason"] == .string("second-yellow")
            if card["outcome"] == .string("yellow-card") || secondYellow {
                try S.add(&row,"yellow_cards",1,defaultZero:true)
                if try S.integer(row["yellow_cards"]) % 5 == 0 { player["suspension_matches"] = S.number(max(1,player.matchInt("suspension_matches"))) }
            }
            if card["outcome"] == .string("red-card") {
                try S.add(&row,"red_cards",1,defaultZero:true)
                player["suspension_matches"] = S.number(max(secondYellow ? 1 : 3,player.matchInt("suspension_matches")))
            }
            // Source writes a statistics row only for an actual supported card outcome.
            if card["outcome"] == .string("yellow-card") || secondYellow || card["outcome"] == .string("red-card") { try S.put(&playerStats,key,.object(row)) }
            players[index] = .object(player)
        }
        world["players"] = .array(players)
        let divisions = try S.rows(world["divisions"])
        var tables = world["tables"] ?? .array([])
        if divisions.contains(where:{$0["name"] == fixture["competition"]}) {
            for (key,goals,against) in [(home,homeGoals,awayGoals),(away,awayGoals,homeGoals)] {
                var row = try S.fields(S.at(tables,key)); try S.table(&row,goals:goals,against:against); try S.put(&tables,key,.object(row))
            }
        }
        for (key,goals,against) in [(home,homeGoals,awayGoals),(away,awayGoals,homeGoals)] {
            var row: S.Fields
            if let old = S.at(clubStats,key), old != .null { row = try S.fields(old) }
            else { row = ["played":S.number(0),"goals_for":S.number(0),"goals_against":S.number(0)] }
            try S.add(&row,"played",1); try S.add(&row,"goals_for",goals); try S.add(&row,"goals_against",against); try S.put(&clubStats,key,.object(row))
        }
        for (field,stat) in [("goals","goals"),("assists","assists")] {
            for item in try S.rows(result[field]) {
                let key = try S.integer(item["player_key"]); guard original[key] != nil else { throw Failure.malformedInput }
                var row = try S.fields(S.at(playerStats,key)); try S.add(&row,stat,1,defaultZero:true); try S.put(&playerStats,key,.object(row))
            }
        }
        let substituteKeys = try Set(S.rows(result["substitutions"]).map{try S.integer($0["player_key"])})
        for rating in try S.rows(result["ratings"]) {
            let key = try S.integer(rating["player_key"])
            guard let player = original[key] else { throw Failure.malformedInput }
            var row = try S.fields(S.at(playerStats,key)); try S.add(&row,"appearances",1,defaultZero:true)
            if substituteKeys.contains(key) { try S.add(&row,"substitute_appearances",1,defaultZero:true) }
            let club = try S.integer(player["club_key"])
            if player["position"] == .string("Goalkeeper") { try S.add(&row,"goals_conceded",club == home ? awayGoals : homeGoals,defaultZero:true) }
            try S.add(&row,"rating_total_tenths",try S.integer(rating["rating_tenths"]),defaultZero:true)
            if club == human {
                var history = row["performance_ratings"]?.array ?? []
                history.append(.object(["fixture_index":S.number(fixtureIndex),"rating_tenths":rating["rating_tenths"]!]))
                row["performance_ratings"] = .array(history)
            }
            try S.put(&playerStats,key,.object(row))
        }
        for injury in try S.rows(result["injuries"]) {
            let key = try S.integer(injury["player_key"]); guard original[key] != nil else { throw Failure.malformedInput }
            var row = try S.fields(S.at(playerStats,key)); try S.add(&row,"injuries",1,defaultZero:true); try S.put(&playerStats,key,.object(row))
        }
        statistics["clubs"] = clubStats; statistics["players"] = playerStats; world["season_statistics"] = .object(statistics)
        guard let homeName = result["home_club"]?.string, let awayName = result["away_club"]?.string, let man = result["man_of_the_match"]?["player_name"]?.string, let competition = fixture["competition"]?.string, let round = fixture["round"] else { throw Failure.malformedInput }
        var reports = world["match_reports"] ?? .array([])
        try S.put(&reports,fixtureIndex,.object(["report_version":S.number(2),"competition":.string(competition),"round":round,"home_club":.string(homeName),"away_club":.string(awayName),"home_goals":S.number(homeGoals),"away_goals":S.number(awayGoals),"man_of_the_match":.string(man)]))
        world["match_reports"] = reports
        if rankTables { try S.rank(&tables,divisions:divisions) }
        world["tables"] = tables
        return try LocalWorldState(state:.object(world))
    }
}
