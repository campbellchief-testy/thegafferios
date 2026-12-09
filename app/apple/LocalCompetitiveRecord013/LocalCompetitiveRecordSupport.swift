import Foundation

/// The small mutation closure reached by PHP SeasonEngine.recordMatch, not a season coordinator.
internal enum LocalCompetitiveRecordSupport {
    typealias Fields = [String:LocalJSONValue]
    static func fields(_ value: LocalJSONValue?) throws -> Fields {
        if let fields = value?.object { return fields }
        if value == nil || value == .null || value == .array([]) { return [:] }
        throw LocalCompetitiveRecord.Failure.malformedInput
    }
    static func integer(_ value: LocalJSONValue?) throws -> Int {
        guard let number = value?.integer, let result = Int(exactly:number) else { throw LocalCompetitiveRecord.Failure.malformedInput }
        return result
    }
    static func rows(_ value: LocalJSONValue?) throws -> [LocalJSONValue] {
        guard let rows = value?.array else { throw LocalCompetitiveRecord.Failure.malformedInput }; return rows
    }
    static func at(_ value: LocalJSONValue?, _ key: Int) -> LocalJSONValue? {
        if let rows = value?.array, rows.indices.contains(key) { return rows[key] }
        return value?.object?[String(key)]
    }
    /// Preserve PHP sequential integer arrays versus sparse integer-key objects.
    static func put(_ value: inout LocalJSONValue, _ key: Int, _ row: LocalJSONValue) throws {
        guard key >= 0 else { throw LocalCompetitiveRecord.Failure.malformedInput }
        if value == .null { value = .array([]) }
        if case .array(var rows) = value {
            if key == rows.count { rows.append(row); value = .array(rows); return }
            if rows.indices.contains(key) { rows[key] = row; value = .array(rows); return }
            var map = Dictionary(uniqueKeysWithValues:rows.enumerated().map{(String($0.offset),$0.element)})
            map[String(key)] = row; value = .object(map); return
        }
        var map = try fields(value); map[String(key)] = row; value = .object(map)
    }
    static func number(_ n: Int) -> LocalJSONValue { .integer(Int64(n)) }
    static func add(_ row: inout Fields, _ name: String, _ delta: Int, defaultZero: Bool = false) throws {
        let before = defaultZero && (row[name] == nil || row[name] == .null) ? 0 : try integer(row[name])
        let (after,overflow) = before.addingReportingOverflow(delta)
        guard !overflow else { throw LocalCompetitiveRecord.Failure.malformedInput }; row[name] = number(after)
    }
    static func records(_ world: inout Fields, home: Int, away: Int, homeGoals: Int, awayGoals: Int) throws {
        var records = world["club_records"] ?? .array([])
        if records == .null { records = .array([]) }
        let defaults = ["league_wins","fa_cup_wins","league_cup_wins","longest_winning_run","longest_unbeaten_run","longest_winless_run","longest_losing_run","most_goals_scored","most_goals_conceded","current_winning_run","current_unbeaten_run","current_winless_run","current_losing_run"]
        for club in try rows(world["clubs"]) {
            let key = try integer(club["club_key"])
            var record: Fields
            if let old = at(records,key), old != .null { record = try fields(old) }
            else { record = Dictionary(uniqueKeysWithValues:defaults.map{($0,number(0))}); record["honours"] = .array([]) }
            if record["season_history"] == nil || record["season_history"] == .null { record["season_history"] = .array([]) }
            try put(&records,key,.object(record))
        }
        for (key,goals,against) in [(home,homeGoals,awayGoals),(away,awayGoals,homeGoals)] {
            var row = try fields(at(records,key)); let won = goals > against, lost = goals < against
            for (name,increase) in [("current_winning_run",won),("current_losing_run",lost),("current_unbeaten_run",!lost),("current_winless_run",!won)] {
                if increase { try add(&row,name,1) } else { row[name] = number(0) }
            }
            for (longest,current) in [("longest_winning_run","current_winning_run"),("longest_losing_run","current_losing_run"),("longest_unbeaten_run","current_unbeaten_run"),("longest_winless_run","current_winless_run")] {
                row[longest] = number(max(try integer(row[longest]),try integer(row[current])))
            }
            row["most_goals_scored"] = number(max(try integer(row["most_goals_scored"]),goals))
            row["most_goals_conceded"] = number(max(try integer(row["most_goals_conceded"]),against))
            try put(&records,key,.object(row))
        }
        world["club_records"] = records
    }
    static func confidenceChange(_ player: Fields, _ change: Int) -> Int {
        if change == 0 { return 0 }
        let experience = LocalMatchSkills.experience(player), scale = max(45,105-experience/4)
        var adjusted = max(1,LocalPHPNumber.round(Double(abs(change)*scale)/100))
        if change > 0 && experience >= 225 && player.matchInt("confidence",default:128) >= 205 { adjusted = max(1,adjusted/3) }
        return change > 0 ? adjusted : -adjusted
    }
    static func confidence(_ world: inout Fields, home: Int, away: Int, homeGoals: Int, awayGoals: Int, result: Fields) throws {
        var runs = world["confidence_runs"] ?? .array([]), players = try rows(world["players"])
        for (club,outcome) in [(home,homeGoals == awayGoals ? 0 : homeGoals > awayGoals ? 1 : -1),(away,awayGoals == homeGoals ? 0 : awayGoals > homeGoals ? 1 : -1)] {
            let previous = try at(runs,club).map{try integer($0)} ?? 0
            let run = outcome > 0 ? max(1,previous+1) : outcome < 0 ? min(-1,previous-1) : 0
            try put(&runs,club,number(run))
            let shock = result["shock_result"] == .bool(true)
            let change = outcome > 0 && shock ? 45 : outcome < 0 && shock ? -24 : outcome > 0 && run >= 5 ? 18 : outcome > 0 ? 12 : outcome < 0 && previous >= 3 ? -20 : outcome < 0 ? -12 : 1
            for index in players.indices {
                var player = try fields(players[index]); if try integer(player["club_key"]) != club { continue }
                let delta = confidenceChange(player,change + (try integer(player["player_key"]) % 5)-2)
                let confidence = max(20,min(255,(try integer(player["confidence"]))+delta))
                player["confidence"] = number(confidence)
                player["skill"] = .string(LocalWorldPlayers.skill(LocalMatchSkills.observedRating(try integer(player["ability"]),assessmentSeed:try integer(player["assessment_seed"]),skillIndex:0,form:try integer(player["form"]),confidence:confidence)))
                players[index] = .object(player)
            }
        }
        world["confidence_runs"] = runs; world["players"] = .array(players)
    }
    static func table(_ row: inout Fields, goals: Int, against: Int) throws {
        try add(&row,"played",1); try add(&row,"goals_for",goals); try add(&row,"goals_against",against)
        if goals > against { try add(&row,"won",1); try add(&row,"points",3) }
        else if goals == against { try add(&row,"drawn",1); try add(&row,"points",1) }
        else { try add(&row,"lost",1) }
    }
    static func rank(_ tables: inout LocalJSONValue, divisions: [LocalJSONValue]) throws {
        for division in divisions {
            let keys = try rows(division["clubs"]).map{try integer($0)}
            var values: [Int:[Int]] = [:]
            for key in keys {
                let row = try fields(at(tables,key))
                values[key] = [try integer(row["points"]),try integer(row["goals_for"])-integer(row["goals_against"]),try integer(row["goals_for"]),-key]
            }
            let ordered = keys.sorted{ values[$1]!.lexicographicallyPrecedes(values[$0]!) }
            for (offset,key) in ordered.enumerated() { var row = try fields(at(tables,key)); row["rank"] = number(offset+1); try put(&tables,key,.object(row)) }
        }
    }
}
