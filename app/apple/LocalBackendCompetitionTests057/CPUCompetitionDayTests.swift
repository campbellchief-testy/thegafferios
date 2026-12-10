import Foundation

enum CPUCompetitionDayTests {
    typealias V = DomainValue
    typealias C = LocalCPUCompetitionDays
    static func fixture(_ date:String,_ home:Int,_ away:Int,_ competition:String = "Premier League",_ round:Int = 1,played:Bool = false,knockout:Bool = false,final:Bool = false)->V {
        .object(["date":.string(date),"home_club_key":.integer(Int64(home)),"away_club_key":.integer(Int64(away)),"competition":.string(competition),"round":.integer(Int64(round)),"home_goals":played ? .integer(1):.null,"away_goals":played ? .integer(0):.null,"winner_club_key":played && knockout ? .integer(Int64(home)):.null,"knockout":.bool(knockout),"is_final":.bool(final)])
    }
    static func indexed(_ value:V?,_ key:Int)->V? {
        if let rows = value?.array { return rows.indices.contains(key) ? rows[key]:nil }
        return value?[String(key)]
    }
    static func context(_ t:BackendDomainTestSupport,_ fixtures:[V],removeSquads:Set<Int> = [])throws->LocalDomesticCupState {
        let w = try t.edit(t.base) { w in
            w["fixtures"] = .array(fixtures)
            w["players"] = .array(w["players"]!.array!.filter{!removeSquads.contains(Int($0["club_key"]!.integer!))})
            var cups = w["cups"]!.object!
            // Source-defined inactive cup: keep real cup data, but explicitly no active indexes.
            for name in ["FA Cup","League Cup"] { var c = cups[name]!.object!; c["fixture_indexes"] = .array([]); cups[name] = .object(c) }
            w["cups"] = .object(cups)
        }
        return try LocalDomesticCupState(world:w,cupOrder:["League Cup","FA Cup"])
    }
    static func assertReport(_ t:BackendDomainTestSupport,_ world:LocalWorldState,_ index:Int)throws {
        let f = world.state["fixtures"]!.array![index], report = indexed(world.state["match_reports"],index)
        try t.check(f["home_goals"]?.integer != nil && f["away_goals"]?.integer != nil,"real native CPU score exists")
        try t.check(report?["home_goals"] == f["home_goals"] && report?["away_goals"] == f["away_goals"],"record uses actual scored fixture at stable index")
        try t.check(report?["competition"] == f["competition"] && report?["man_of_the_match"]?.string?.isEmpty == false,"real event/record identity retained")
    }
    static func run(_ t:BackendDomainTestSupport)throws {
        try managed(t)
        try unmanaged(t)
        try appendedCup(t)
    }
    static func managed(_ t:BackendDomainTestSupport)throws {
        let fixtures = [
            fixture("2026-08-15",1,2),
            fixture("2026-08-08",3,4),
            fixture("2026-08-15",0,5,played:true), // supplied played human fact establishes cutoff, not simulated output
            fixture("2026-08-15",9,10),
            fixture("2026-08-22",11,12),
            fixture("2026-08-08",0,6),
            fixture("2026-08-08",13,14,"FA Cup",7,knockout:true,final:true),
            fixture("2026-09-05",14,15,played:true),
            fixture("2026-08-08",7,8,"League Cup",1,knockout:true)
        ]
        let input = try context(t,fixtures,removeSquads:[1,2,3,4,7,8]), before = input.world
        print("INPUT real managed native CPU catch-up; no expected scores")
        let caught = try C.completePlayedMatchdays(state:input,humanClubKey:0), w = caught.world
        try t.test("020 managed cutoff excludes future human pending and watchable final") {
            for index in [0,1,3,8] { try assertReport(t,w,index) }
            for index in [2,4,5,6,7] { try t.check(w.state["fixtures"]!.array![index] == fixtures[index],"excluded/played fixture retained at \(index)") }
            try t.check(w.state["active_fixture_index"] == nil,"temporary active index cleared")
            try t.check(w.state["calendar"] == before.state["calendar"] && w.state["economy"] == before.state["economy"],"CPU computation is not a weekly/clock settlement")
            try t.check(caught.cupOrder == ["League Cup","FA Cup"],"explicit cup traversal order retained")
            try t.check(input.world == before,"caller unchanged after actual CPU games")
        }
        try t.test("020 managed date sort and equal-date index order witnessed by emergency allocations") {
            let old = Set(before.state["players"]!.array!.map{$0["player_key"]!.integer!}), added = w.state["players"]!.array!.filter{!old.contains($0["player_key"]!.integer!)}
            try t.check(!added.isEmpty && added[0]["club_key"] == .integer(3),"earlier index1 game creates first emergency squad, not later index0")
            let firstKeys = [3,4,7,8,1,2].map{club in added.first{$0["club_key"] == .integer(Int64(club))}!["player_key"]!.integer!}
            try t.check(zip(firstKeys,firstKeys.dropFirst()).allSatisfy{$0.0 < $0.1},"date then original-index processing order, including same-day cup")
            try t.check(Set(w.state["players"]!.array!.map{$0["player_key"]!.integer!}).count == w.state["players"]!.array!.count,"real emergency identities never collide")
        }
        try t.test("020 managed fitness settled while nonparticipant club and human fitness retained") {
            let old = before.state["players"]!.array!, new = w.state["players"]!.array!
            try t.check(old.filter{$0["club_key"] == .integer(9)}.contains{p in new.first{$0["player_key"] == p["player_key"]}?["fitness"] != p["fitness"]},"real played CPU squad receives fitness aftermath")
            for p in old where p["club_key"] == .integer(0) || p["club_key"] == .integer(11) {
                try t.check(new.first{$0["player_key"] == p["player_key"]}?["fitness"] == p["fitness"],"excluded club fitness untouched")
            }
            try t.check(w.state["fixtures"]!.array![8]["winner_club_key"]?.integer != nil,"managed knockout winner assigned")
            try t.check(indexed(w.state["tables"],7)?["played"] == before.state["tables"]?.array?[7]["played"],"cup match does not inflate league table")
            try t.check(indexed(w.state["season_statistics"]?["clubs"],7)?["played"] == .integer(1),"cup still updates competitive club statistics")
        }
        try t.test("020 repeated managed catch-up does not recompute scored fixtures") {
            try t.check(try C.completePlayedMatchdays(state:caught,humanClubKey:0).world == w,"no repeated score fitness stats or report mutation")
        }
        try t.test("020 no played human cutoff still performs real cup entry refresh") {
            let unplayed = try context(t,[fixture("2026-08-08",1,2)])
            let w = try t.edit(unplayed.world) { w in
                var cups = w["cups"]!.object!
                for name in ["FA Cup","League Cup"] { var c = cups[name]!.object!; c.removeValue(forKey:"entry_rounds"); cups[name] = .object(c) }
                w["cups"] = .object(cups)
            }
            let result = try C.completePlayedMatchdays(state:LocalDomesticCupState(world:w,cupOrder:unplayed.cupOrder),humanClubKey:0)
            try t.check(result.world.state["fixtures"] == w.state["fixtures"],"no cutoff no CPU game")
            try t.check(result.world.state["cups"]?["FA Cup"]?["entry_rounds"]?.array?.isEmpty == false,"actual pre-cutoff entry refresh retained")
            try t.check(result.world.state["cups"] != w.state["cups"],"early return not falsely treated as no-op")
        }
    }
    static func unmanaged(_ t:BackendDomainTestSupport)throws {
        let fixtures = [
            fixture("2026-08-08",9,10),
            fixture("2026-08-08",3,4),
            fixture("2026-08-08",0,5,knockout:true), // source league-name filter includes this supplied knockout-marked league fact
            fixture("2026-08-15",1,2),
            fixture("2026-08-01",7,8,"FA Cup",3,knockout:true),
            fixture("2026-08-08",6,11,played:true)
        ]
        let input = try context(t,fixtures,removeSquads:[9,10,3,4]), before = input.world
        print("INPUT real unmanaged earliest league day including human; no expected scores")
        let advanced = try C.advanceUnmanagedLeagueWeek(world:before), w = advanced.world
        try t.test("020 unmanaged earliest league date includes human but excludes cups future and played") {
            try t.check(advanced.date == "2026-08-08","cup's earlier date is not an unmanaged league day")
            for i in [0,1,2] { try assertReport(t,w,i) }
            for i in [3,4,5] { try t.check(w.state["fixtures"]!.array![i] == fixtures[i],"unmanaged exclusion at stable index \(i)") }
            try t.check(indexed(w.state["tables"],0)?["played"] == .integer(1),"human league result really recorded")
            try t.check(w.state["fixtures"]!.array![2]["winner_club_key"] == .null,"unmanaged omits winner assignment even for supplied knockout flag")
            try t.check(w.state["active_fixture_index"] == nil,"unmanaged temporary active index cleared")
        }
        try t.test("020 unmanaged keeps original fixture order witnessed by real emergency player IDs") {
            let keys = Set(before.state["players"]!.array!.map{$0["player_key"]!.integer!}), added = w.state["players"]!.array!.filter{!keys.contains($0["player_key"]!.integer!)}
            try t.check(added.first?["club_key"] == .integer(9),"higher club-key first fixture processed first")
            let first = [9,10,3,4].map{club in added.first{$0["club_key"] == .integer(Int64(club))}!["player_key"]!.integer!}
            try t.check(zip(first,first.dropFirst()).allSatisfy{$0.0 < $0.1},"original array order, not club-key order")
        }
        try t.test("020 unmanaged omits fitness cup and clock phases while records change") {
            for p in before.state["players"]!.array! {
                let after = t.player(w,Int(p["player_key"]!.integer!))!
                try t.check(after["fitness"] == p["fitness"] && after["injury_matches"] == p["injury_matches"],"no fitness/injury settlement for original player")
            }
            try t.check(w.state["cups"] == before.state["cups"] && w.state["calendar"] == before.state["calendar"] && w.state["economy"] == before.state["economy"],"no cup ensure/advance, no week or money authority")
            try t.check(w.state["season_statistics"] != before.state["season_statistics"],"actual competitive records did change")
            try t.check(input.world == before,"unmanaged caller immutable")
        }
        try t.test("020 unmanaged with no pending league fixture returns nil date and exact input") {
            let cupOnly = try context(t,[fixture("2026-08-01",7,8,"FA Cup",3,knockout:true)])
            let result = try C.advanceUnmanagedLeagueWeek(world:cupOnly.world)
            try t.check(result.date == nil && result.world == cupOnly.world,"no league opportunity not a manufactured week")
        }
    }
    static func appendedCup(_ t:BackendDomainTestSupport)throws {
        // Completed round4 INPUT facts establish four winners. The scheduler, not this test, appends round5.
        var fs = [fixture("2027-02-01",0,15,played:true)]
        for i in 0..<4 { fs.append(fixture("2026-09-30",1+i*2,2+i*2,"League Cup",4,played:true,knockout:true)) }
        let input = try context(t,fs)
        let w = try t.edit(input.world) { w in
            var cups = w["cups"]!.object!, league = cups["League Cup"]!.object!
            league["winner"] = .null; league["current_round"] = .integer(4); league["fixture_indexes"] = .array((1...4).map{.integer(Int64($0))}); league["byes"] = .array([]); league["rounds"] = .object(["4":.array((1...4).map{.integer(Int64($0))})])
            cups["League Cup"] = .object(league); w["cups"] = .object(cups)
        }
        let state = try LocalDomesticCupState(world:w,cupOrder:input.cupOrder)
        let first = try C.completePlayedMatchdays(state:state,humanClubKey:0), ids = first.world.state["cups"]!["League Cup"]!["fixture_indexes"]!.array!.map{Int($0.integer!)}
        try t.test("020 post-fixed-loop cup append remains unplayed despite already eligible date") {
            try t.check(ids == [5,6] && first.world.state["fixtures"]?.array?.count == 7,"actual round5 appended only after fixed CPU indexes")
            for i in ids { let f = first.world.state["fixtures"]!.array![i]; try t.check(f["home_goals"] == .null && f["round"] == .integer(5) && f["date"] == .string("2026-10-21"),"new due fixture is genuinely unplayed, not skipped by a future-date excuse") }
            try t.check(w.state["fixtures"]?.array?.count == 5,"caller has no speculative appended fixture")
        }
        print("INPUT next native CPU call plays scheduler-appended due cup round")
        let second = try C.completePlayedMatchdays(state:first,humanClubKey:0)
        try t.test("020 next call plays same appended fixture index and identity then advances cup") {
            let a = first.world.state["fixtures"]!.array!, b = second.world.state["fixtures"]!.array!
            for i in ids {
                for field in ["competition","round","date","home_club_key","away_club_key","knockout"] { try t.check(a[i][field] == b[i][field],"appended fixture identity survives next CPU call at \(i)") }
                try assertReport(t,second.world,i)
                try t.check(b[i]["winner_club_key"]?.integer != nil,"real knockout winner used")
            }
            try t.check(second.world.state["cups"]?["League Cup"]?["current_round"] == .integer(6),"played appended round causes real later scheduling")
            try t.check(b.count > a.count && b.last?["home_goals"] == .null,"newly appended following round again stays unplayed")
            try t.check(first.world.state["fixtures"]!.array![ids[0]]["home_goals"] == .null,"second call does not mutate first result")
        }
    }
}
