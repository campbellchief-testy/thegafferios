import Foundation

internal enum LocalFootballViews {
    static func club(_ world: LocalWorldState) throws -> LocalJSONValue {
        let key = Int(world.state["human_club_key"]!.integer!); var c = world.state["clubs"]!.array![key].object!
        for field in ["club_key","source_name","strength"] { c.removeValue(forKey:field) }
        return .object(["club":.object(c)])
    }
    static func squad(_ original: LocalWorldState) throws -> LocalJSONValue {
        try squadWithPreparedClock(LocalContractClock.ensure(original))
    }
    /// The prepared endpoint already ran ContractClock.ensure before domestic draws; do not run Europe here.
    static func squadWithPreparedClock(_ original:LocalWorldState)throws->LocalJSONValue {
        var world=original
        try LocalCalendarViews.requireInitialized(world,domesticOnly:true)
        let human = Int(world.state["human_club_key"]!.integer!), fixtures = world.state["fixtures"]!.array!
        let indexes = fixtures.indices.filter{fixtures[$0]["home_goals"] == .null && (fixtures[$0]["home_club_key"] == .integer(Int64(human)) || fixtures[$0]["away_club_key"] == .integer(Int64(human)))}.sorted{ let l = fixtures[$0]["date"]!.string!, r = fixtures[$1]["date"]!.string!; return l == r ? $0 < $1 : l < r }
        if let next = indexes.first { var root = world.state.object!; root["active_fixture_index"] = .integer(Int64(next)); world = try LocalWorldState(state:.object(root)) }
        let called = Set(try LocalLineupValidator.calledUpPlayers(world:world)), counts = LocalPlayerViews.counts(world,clubKey:human)
        let players = try world.state["players"]!.array!.compactMap(\.object).filter{$0.matchInt("club_key") == human}.map { p -> LocalJSONValue in
            let key = p.matchInt("player_key"), reserve = LocalPlayerViews.reserve(p), callup = called.contains(key), age = p.matchInt("age")
            let availability = reserve ? "Reserves" : p.matchInt("injury_matches") > 0 ? "Injured" : p.matchInt("suspension_matches") > 0 ? "Suspended" : callup ? "International Call-up" : "Available"
            return .object(["selection_key":.integer(Int64(key)),"name":p["name"]!,"position":p["position"]!,"proficiency":p["proficiency"]!,"preferred_foot":p["preferred_foot"]!,"age":p["age"]!,"country":.string(p.matchString("country",default:"England")),"skill":p["skill"]!,"valuation_minor_units":.integer(Int64(LocalTransferPricing.valuation(p))),"skills":LocalPlayerViews.skills(p),"scout_report":LocalPlayerViews.scout(p),"condition":.string(LocalPlayerFitness.label(p.matchInt("fitness"))),"form":.string(LocalPlayerFitness.label(p.matchInt("form"))),"confidence":.string(LocalPlayerViews.confidence(p.matchInt("confidence"))),"squad_status":.string(reserve ? "reserve" : "main"),"availability":.string(availability),"suspension_matches":.integer(Int64(p.matchInt("suspension_matches"))),"international_call_up":.bool(callup),"role":.string(age <= 21 ? "Prospect" : age >= 30 ? "Experienced" : "First team"),"contract":.string(try LocalContractClock.isExpired(world,player:.object(p)) ? "Expired" : "\(LocalContractClock.gamesRemaining(world,player:.object(p))) games remaining"),"transfer_history":p["transfer_history"]?.object != nil || p["transfer_history"]?.array != nil ? p["transfer_history"]! : .array([]),"player_history":.array(LocalPublicViews.history(p["player_history"])),"statistics":LocalPlayerViews.statistics(world,player:p)])
        }
        return .object(["club_name":world.state["clubs"]!.array![human]["name"]!,"main_squad_limit":.integer(25),"overall_squad_limit":.integer(35),"main_squad_count":.integer(Int64(counts.main)),"reserve_squad_count":.integer(Int64(counts.reserve)),"players":.array(players)])
    }
    static func divisions(_ world: LocalWorldState) throws -> LocalJSONValue {
        let clubs = world.state["clubs"]!.array!
        let divisions = world.state["divisions"]!.array!.map { value -> LocalJSONValue in
            let d = value.object!, keys = d["clubs"]!.array!.map{Int($0.integer!)}
            let rows = LocalClubRecordViews.ordered(keys,tables:world.state["tables"]).map { key -> LocalJSONValue in
                var row = LocalClubRecordViews.indexed(world.state["tables"],key)!.object!, record = LocalClubRecordViews.records(world,clubKey:key)
                row.removeValue(forKey:"club_key"); row["club_name"] = clubs[key]["name"]!
                for field in ["current_winning_run","current_unbeaten_run","current_winless_run","current_losing_run","honours"] { record.removeValue(forKey:field) }
                row["records"] = .object(record); return .object(row)
            }
            return .object(["name":d["name"]!,"country":.string(d.matchString("country",default:"England")),"table":.array(rows)])
        }
        return .object(["divisions":.array(divisions)])
    }
}
