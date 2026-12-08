import Foundation

internal enum LocalClubRecordViews {
    static func indexed(_ value: LocalJSONValue?, _ key: Int) -> LocalJSONValue? { LocalEconomyState.indexed(value,key) }
    static func ordered(_ keys: [Int], tables: LocalJSONValue?) -> [Int] {
        keys.sorted { l,r in
            let a = indexed(tables,l)?.object ?? [:], b = indexed(tables,r)?.object ?? [:]
            let av = [a.matchInt("points"),a.matchInt("goals_for")-a.matchInt("goals_against"),a.matchInt("goals_for"),-l], bv = [b.matchInt("points"),b.matchInt("goals_for")-b.matchInt("goals_against"),b.matchInt("goals_for"),-r]
            return bv.lexicographicallyPrecedes(av)
        }
    }
    static func records(_ world: LocalWorldState, clubKey: Int) -> [String:LocalJSONValue] {
        if let value = indexed(world.state["club_records"],clubKey), value != .null {
            var existing = value.object ?? Dictionary(uniqueKeysWithValues:(value.array ?? []).enumerated().map{(String($0.offset),$0.element)})
            existing.defaultValue("season_history",.array([])); return existing
        }
        var record = Dictionary(uniqueKeysWithValues:["league_wins","fa_cup_wins","league_cup_wins","longest_winning_run","longest_unbeaten_run","longest_winless_run","longest_losing_run","most_goals_scored","most_goals_conceded","current_winning_run","current_unbeaten_run","current_winless_run","current_losing_run"].map{($0,LocalJSONValue.integer(0))})
        record["honours"] = .array([]); record["season_history"] = .array([]); return record
    }
}
