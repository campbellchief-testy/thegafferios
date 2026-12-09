import Foundation

internal enum LocalCalendarViews {
    static func requireInitialized(_ world: LocalWorldState,domesticOnly:Bool=false) throws {
        guard let cups=world.state["cups"]?.object,Set(cups.keys) == ["FA Cup","League Cup"] else{throw LocalPublicViews.Failure.unpreparedCompetition}
        for value in cups.values{guard value["fixture_indexes"]?.array != nil else{throw LocalPublicViews.Failure.unpreparedCompetition}}
        if domesticOnly{return}
        guard let europe=world.state["european_competitions"]?.object,Set(europe.keys) == ["European Cup","Cup Winners' Cup","UEFA Cup"]else{throw LocalPublicViews.Failure.unpreparedCompetition}
        for value in europe.values{guard value["fixture_indexes"]?.array != nil else{throw LocalPublicViews.Failure.unpreparedCompetition}}
    }
    static func date(_ raw: String) throws -> Date {
        let f = DateFormatter(); f.locale = Locale(identifier:"en_US_POSIX"); f.calendar = Calendar(identifier:.gregorian); f.timeZone = TimeZone(secondsFromGMT:0); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        guard let d = f.date(from:raw), f.string(from:d) == raw else { throw LocalPublicViews.Failure.invalidDate }; return d
    }
    static func shift(_ raw: String, days: Int) throws -> String {
        var c = Calendar(identifier:.gregorian); c.timeZone = TimeZone(secondsFromGMT:0)!
        let value = c.date(byAdding:.day,value:days,to:try date(raw))!, p = c.dateComponents([.year,.month,.day],from:value)
        return String(format:"%04d-%02d-%02d",p.year!,p.month!,p.day!)
    }
    static func watchable(_ fixture: LocalJSONValue) -> Bool {
        let name = fixture["competition"]?.string ?? ""
        guard fixture["is_final"] == .bool(true), !["Cup Winners' Cup","UEFA Cup"].contains(name) else { return false }
        return name == "European Cup" || (["FA Cup","League Cup"].contains(name) && fixture["round"] == .integer(7))
    }
    static func friendlyClub(_ world: LocalWorldState) -> Int {
        let w = world.state, human = Int(w["human_club_key"]!.integer!)
        if let key = w["calendar"]?["friendly_club_key"]?.integer { return Int(key) }
        let season = w["calendar"]!["season"]!.integer!, jobs = LocalPublicViews.values(w["living"]?["manager"]?["employment_history"])
        if let job = jobs.first(where:{($0["from_season"]?.integer ?? 0) <= season && ($0["to_season"] == .null || ($0["to_season"]?.integer ?? 0) >= season)}), let index = w["clubs"]!.array!.firstIndex(where:{$0["name"] == job["club_name"]}) { return index }
        return human
    }
    static func fixtures(_ world: LocalWorldState) throws -> LocalJSONValue {
        try requireInitialized(world)
        let w = world.state, clubs = w["clubs"]!.array!, raw = w["fixtures"]!.array!, human = w["human_club_key"]!.integer!, owner = friendlyClub(world), calendar = w["calendar"]!, start = raw[0]["date"]!.string!, started = raw.contains{$0["home_goals"] != .null}
        var rows = try calendar["friendly_opponents"]!.array!.enumerated().map { slot,opponent -> LocalJSONValue in
            let old = LocalEconomyState.indexed(calendar["friendly_results"],slot), home = Int(old?["home_club_key"]?.integer ?? (slot%2 == 0 ? Int64(owner) : opponent.integer!)), away = Int(old?["away_club_key"]?.integer ?? (slot%2 == 0 ? opponent.integer! : Int64(owner)))
            return .object(["fixture_index":.integer(Int64(-4+slot)),"competition":.string("Pre-season friendly"),"round":.integer(Int64(slot+1)),"date":.string(try shift(start,days:-(4-slot)*7)),"home_club":clubs[home]["name"]!,"away_club":clubs[away]["name"]!,"home_strength":clubs[home]["strength"]!,"away_strength":clubs[away]["strength"]!,"home_goals":old?["home_goals"] ?? .null,"away_goals":old?["away_goals"] ?? .null,"playable":.bool(!started && Int64(owner) == human)])
        }
        rows += raw.enumerated().map { index,f in
            let home = Int(f["home_club_key"]!.integer!), away = Int(f["away_club_key"]!.integer!), final = watchable(f)
            return .object(["fixture_index":.integer(Int64(index)),"competition":f["competition"]!,"round":f["round"]!,"leg":f["leg"] ?? .null,"date":f["date"]!,"home_club":clubs[home]["name"]!,"away_club":clubs[away]["name"]!,"home_strength":clubs[home]["strength"]!,"away_strength":clubs[away]["strength"]!,"home_goals":f["home_goals"]!,"away_goals":f["away_goals"]!,"playable":.bool(Int64(home) == human || Int64(away) == human || final),"watchable_final":.bool(final)])
        }
        rows.sort { a,b in let l = a["date"]!.string!, r = b["date"]!.string!; return l == r ? a["fixture_index"]!.integer! < b["fixture_index"]!.integer! : l < r }
        return .object(["fixtures":.array(rows)])
    }
    static func currentWeek(_ world: LocalWorldState) throws -> Int {
        let w = world.state, human = w["human_club_key"]!.integer!, raw = w["fixtures"]!.array!, calendar = w["calendar"]!, start = raw[0]["date"]!.string!
        var dates: [String] = []
        for slot in calendar["friendly_opponents"]!.array!.indices where LocalEconomyState.indexed(calendar["friendly_results"],slot) == nil || LocalEconomyState.indexed(calendar["friendly_results"],slot) == .null { dates.append(try shift(start,days:-(4-slot)*7)) }
        for f in raw where f["home_goals"] == .null { if f["home_club_key"] == .integer(human) || f["away_club_key"] == .integer(human) || watchable(f) { dates.append(f["date"]!.string!) } }
        guard let next = dates.sorted().first else { return calendar["week"]?.integer.map(Int.init) ?? 52 }
        let seconds = try date(next).timeIntervalSince(date(shift(start,days:-28))); return max(1,min(52,max(0,Int(seconds/86400))/7+1))
    }
    /// Canonical-reopened INPUT adapter; raw callers supply their explicit traversal order.
    static func calendar(_ world: LocalWorldState) throws -> LocalJSONValue {
        try requireInitialized(world)
        return try calendar(world,cupOrder:LocalPublicViews.keys(world.state["cups"]!.object!),europeanOrder:LocalPublicViews.keys(world.state["european_competitions"]!.object!))
    }
    static func calendar(_ world:LocalWorldState,cupOrder:[String],europeanOrder:[String])throws->LocalJSONValue {
        try requireInitialized(world)
        let w = world.state, clubs = w["clubs"]!.array!, raw = w["fixtures"]!.array!, cups = w["cups"]!.object!, europe = w["european_competitions"]!.object!
        guard cupOrder.count == Set(cupOrder).count,Set(cupOrder) == Set(cups.keys),europeanOrder.count == Set(europeanOrder).count,Set(europeanOrder) == Set(europe.keys) else{throw LocalPublicViews.Failure.unpreparedCompetition}
        var calendar = w["calendar"]!.object!, summaries: [LocalJSONValue] = []
        calendar["week"] = .integer(Int64(try currentWeek(world)))
        for key in ["friendly_opponents","replacement_friendly_pool"] { calendar[key] = .array(calendar[key]!.array!.map{clubs[Int($0.integer!)]["name"]!}) }
        for name in cupOrder {
            let c = cups[name]!, rounds = c["rounds"]?.object ?? [:]
            let rows = LocalPublicViews.keys(rounds).map { round -> LocalJSONValue in
                let indices = rounds[round]!.array!.map{Int($0.integer!)}; let keys = indices.flatMap{[raw[$0]["home_club_key"]!.integer!,raw[$0]["away_club_key"]!.integer!]}
                return .object(["round":.integer(Int64(round)!),"date":raw[indices[0]]["date"]!,"ties":.integer(Int64(indices.count)),"clubs":.array(keys.map{clubs[Int($0)]["name"]!})])
            }
            summaries.append(.object(["name":.string(name),"winner":c["winner"]?.integer.map{clubs[Int($0)]["name"]!} ?? .null,"rounds":.array(rows)]))
        }
        for name in europeanOrder {
            let c = europe[name]!, indices = c["fixture_indexes"]!.array!.map{Int($0.integer!)}; var order: [String] = [], batches: [String:[Int]] = [:]
            for i in indices { let f = raw[i], tail = f["leg"]?.integer.map(String.init) ?? f["group_matchday"]?.integer.map(String.init) ?? "final", key = "\(f["round"]!.integer!)-"+tail; if batches[key] == nil { order.append(key) }; batches[key,default:[]].append(i) }
            let rows = order.enumerated().map { i,key -> LocalJSONValue in
                let values = batches[key]!, first = raw[values[0]], keys = values.flatMap{[raw[$0]["home_club_key"]!.integer!,raw[$0]["away_club_key"]!.integer!]}
                let label = first["leg"]?.integer.map{"Round \(first["round"]!.integer!) · Leg \($0)"} ?? first["group_matchday"]?.integer.map{"Group matchday \($0)"} ?? "Final"
                return .object(["round":.integer(Int64(i+1)),"label":.string(label),"date":first["date"]!,"ties":.integer(Int64(values.count)),"clubs":.array(keys.map{clubs[Int($0)]["name"]!})])
            }
            summaries.append(.object(["name":.string(name),"winner":c["winner"]?.integer.map{clubs[Int($0)]["name"]!} ?? .null,"rounds":.array(rows)]))
        }
        return .object(["calendar":.object(calendar),"competitions":.array((cupOrder+europeanOrder).map(LocalJSONValue.string)),"cups":.array(summaries),"competition_details":try competitionDetails(world,cupOrder:cupOrder,europeanOrder:europeanOrder)])
    }
    private static func competitionDetails(_ world:LocalWorldState,cupOrder:[String],europeanOrder:[String]) throws -> LocalJSONValue {
        let w = world.state, cups = w["cups"]!.object!, europe = w["european_competitions"]!.object!, season = Int(w["calendar"]!["season"]!.integer!)
        let dates = ["FA Cup":["10-14","11-04","12-02","12-23","01-13","02-10","03-06"],"League Cup":["08-12","08-19","09-09","09-30","10-21","11-11","11-25"]]
        var result: [LocalJSONValue] = []
        for name in cupOrder {
            let c = cups[name]!, first = (c["rounds"]?.object?.keys.compactMap(Int.init) ?? []).min() ?? 1
            let slots: [LocalJSONValue] = dates[name]!.enumerated().filter{$0.offset+1 >= first}.map { i,md in .object(["round":.integer(Int64(i+1)),"date":.string("\((Int(md.prefix(2))! < 7 ? 2026 : 2025)+season)-"+md)]) }
            result.append(detail(world,name:name,slots:slots,groups:[],winner:c["winner"] ?? .null,stage:""))
        }
        for name in europeanOrder { let c = europe[name]!; result.append(detail(world,name:name,slots:LocalPublicViews.values(c["reserved_dates"]),groups:groups(world,competition:c),winner:c["winner"] ?? .null,stage:c["stage"]?.string ?? "")) }
        return .array(result)
    }
    private static func detail(_ world: LocalWorldState, name: String, slots: [LocalJSONValue], groups: [LocalJSONValue], winner: LocalJSONValue, stage: String) -> LocalJSONValue {
        let clubs = world.state["clubs"]!.array!
        let rows = world.state["fixtures"]!.array!.enumerated().filter{$0.element["competition"] == .string(name)}.map { i,f -> LocalJSONValue in
            var a = LocalJSONValue.null, b = LocalJSONValue.null
            if f["leg"] == .integer(1) && f["home_goals"] != .null && f["away_goals"] != .null { a = f["home_goals"]!; b = f["away_goals"]! }
            else if f["leg"] == .integer(2), let aggregate = f["aggregate"]?.object { a = aggregate["team_b"]!; b = aggregate["team_a"]! }
            return .object(["fixture_index":.integer(Int64(i)),"round":f["round"]!,"leg":f["leg"] ?? .null,"group_matchday":f["group_matchday"] ?? .null,"group":f["european_group"] ?? .null,"date":f["date"]!,"home_club":clubs[Int(f["home_club_key"]!.integer!)]["name"]!,"away_club":clubs[Int(f["away_club_key"]!.integer!)]["name"]!,"home_goals":f["home_goals"]!,"away_goals":f["away_goals"]!,"aggregate_home":a,"aggregate_away":b,"resolved_by":f["resolved_by"] ?? .null])
        }
        return .object(["name":.string(name),"stage":.string(stage),"winner":winner.integer.map{clubs[Int($0)]["name"]!} ?? .null,"fixtures":.array(rows),"slots":.array(slots),"groups":.array(groups)])
    }
    private static func groups(_ world: LocalWorldState, competition: LocalJSONValue) -> [LocalJSONValue] {
        let raw = world.state["fixtures"]!.array!, clubs = world.state["clubs"]!.array!
        return LocalPublicViews.values(competition["groups"]).map { group in
            let keys = group["clubs"]!.array!.map{Int($0.integer!)}; var table: [Int:[String:Int]] = [:]
            for key in keys { table[key] = Dictionary(uniqueKeysWithValues:["played","won","drawn","lost","goals_for","goals_against","points"].map{($0,0)}) }
            for index in group["fixture_indexes"]!.array! { let f = raw[Int(index.integer!)]; guard let homeGoals = f["home_goals"]?.integer, let awayGoals = f["away_goals"]?.integer else { continue }
                for (key,goals,against) in [(Int(f["home_club_key"]!.integer!),Int(homeGoals),Int(awayGoals)),(Int(f["away_club_key"]!.integer!),Int(awayGoals),Int(homeGoals))] { table[key]!["played"]! += 1; table[key]!["goals_for"]! += goals; table[key]!["goals_against"]! += against; if goals > against { table[key]!["won"]! += 1; table[key]!["points"]! += 3 } else if goals == against { table[key]!["drawn"]! += 1; table[key]!["points"]! += 1 } else { table[key]!["lost"]! += 1 } }
            }
            let sorted = keys.enumerated().sorted { a,b in let l = table[a.element]!, r = table[b.element]!, left = [l["points"]!,l["goals_for"]!-l["goals_against"]!,l["goals_for"]!], right = [r["points"]!,r["goals_for"]!-r["goals_against"]!,r["goals_for"]!]; return left == right ? a.offset < b.offset : right.lexicographicallyPrecedes(left) }
            return .object(["name":group["name"]!,"table":.array(sorted.map { row in var t = table[row.element]!.mapValues{LocalJSONValue.integer(Int64($0))}; t["club_name"] = clubs[row.element]["name"]!; return .object(t) })])
        }
    }
}
