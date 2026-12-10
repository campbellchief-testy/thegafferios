import Foundation

/// Scheduler tests supply explicit played facts, never a captured expected world or a fake scheduler.
enum EuropeanStageTests {
    typealias V = DomainValue
    typealias R = LocalEuropeanCompetitionRuntime
    static let names = [R.europeanCup,R.cupWinnersCup,R.uefaCup]
    static func indexes(_ state:LocalEuropeanCompetitionState,_ name:String)->[Int] {
        state.world.state["european_competitions"]![name]!["fixture_indexes"]!.array!.map{Int($0.integer!)}
    }
    static func row(_ state:LocalEuropeanCompetitionState,_ name:String)->V { state.world.state["european_competitions"]![name]! }
    static func facts(_ t:BackendDomainTestSupport,_ state:LocalEuropeanCompetitionState)throws->LocalEuropeanCompetitionState {
        let w = try t.edit(state.world) { w in
            var fixtures = w["fixtures"]!.array!
            for name in state.competitionOrder {
                let competition = row(state,name)
                for index in indexes(state,name) {
                    var f = fixtures[index].object!
                    if competition["stage"] == .string("group-phase") { f["home_goals"] = .integer(0); f["away_goals"] = .integer(0) }
                    else if competition["stage"] == .string("final") {
                        f["home_goals"] = .integer(0); f["away_goals"] = .integer(1); f["winner_club_key"] = f["away_club_key"]!
                    } else { f["home_goals"] = f["leg"] == .integer(1) ? .integer(1):.integer(0); f["away_goals"] = .integer(0) }
                    fixtures[index] = .object(f)
                }
            }
            w["fixtures"] = .array(fixtures)
        }
        return try LocalEuropeanCompetitionState(world:w,competitionOrder:state.competitionOrder)
    }
    static func retainPast(_ t:BackendDomainTestSupport,_ before:LocalEuropeanCompetitionState,_ after:LocalEuropeanCompetitionState)throws {
        let active = Set(before.competitionOrder.flatMap{indexes(before,$0)}), a = before.world.state["fixtures"]!.array!, b = after.world.state["fixtures"]!.array!
        try t.check(b.count >= a.count,"scheduler never truncates old fixture array")
        for index in a.indices where !active.contains(index) { try t.check(a[index] == b[index],"inactive fixture stays byte-value exact at index \(index)") }
        try t.check(after.world.state["calendar"] == before.world.state["calendar"],"scheduler never advances career clocks")
    }
    static func run(_ t:BackendDomainTestSupport)throws {
        let order = [R.uefaCup,R.europeanCup,R.cupWinnersCup]
        let fresh = try t.edit(t.base) { w in
            w.removeValue(forKey:"european_competitions")
            w.removeValue(forKey:"next_european_entrants")
            w["fixtures"] = .array(w["fixtures"]!.array!.filter{!R.isEuropeanFixture(fixture:$0)})
        }
        let empty = try LocalEuropeanCompetitionState(world:fresh,competitionOrder:[])
        let initialized = try R.initialize(state:empty)
        try t.test("015 real initialization appends three complete opening rounds and is idempotent") {
            try t.check(initialized.competitionOrder == names,"new competitions inserted in source order")
            for name in names {
                let ids = indexes(initialized,name), fixtures = initialized.world.state["fixtures"]!.array!
                try t.check(ids.count == 32 && Set(ids).count == 32,"sixteen real two-leg ties")
                try t.check(row(initialized,name)["ties"]?.array?.count == 16,"opening ties materialized")
                try t.check(fixtures[ids[0]]["date"] == .string("2026-09-02") && fixtures[ids[1]]["date"] == .string("2026-09-09"),"source opening dates")
                try t.check(fixtures[ids[0]]["home_club_key"] == fixtures[ids[1]]["away_club_key"],"return fixture reverses teams")
            }
            try t.check(try R.initialize(state:initialized) == initialized,"no duplicate fixtures on initialized repeat")
            try t.check(fresh.state["european_competitions"] == nil,"caller remains uninitialized")
        }
        var state = try LocalEuropeanCompetitionState(world:initialized.world,competitionOrder:order)
        try t.test("015 existing raw order retained while incomplete stage does not advance") {
            let unchanged = try R.advanceCompletedStages(state:state)
            try t.check(unchanged == state,"genuine unplayed stages remain current")
            try t.check(unchanged.competitionOrder == order,"noncanonical traversal is explicit source state")
        }
        try t.test("015 unplayed knockout date repaired but played arbitrary date retained") {
            let ids = indexes(state,R.europeanCup)
            var w = try t.patch(state.world,["fixtures",String(ids[0]),"date"],.string("1999-01-01"))
            w = try t.patch(w,["fixtures",String(ids[1]),"date"],.string("1998-02-02"))
            w = try t.patch(w,["fixtures",String(ids[1]),"home_goals"],.integer(0)); w = try t.patch(w,["fixtures",String(ids[1]),"away_goals"],.integer(0))
            let repaired = try R.initialize(state:LocalEuropeanCompetitionState(world:w,competitionOrder:order))
            try t.check(repaired.world.state["fixtures"]!.array![ids[0]]["date"] == .string("2026-09-02"),"unplayed leg source date repaired")
            try t.check(repaired.world.state["fixtures"]!.array![ids[1]] == w.state["fixtures"]!.array![ids[1]],"played leg whole row retained")
            try t.check(w.state["fixtures"]!.array![ids[0]]["date"] == .string("1999-01-01"),"repair caller immutable")
        }
        try t.test("015 actual round completion resolves aggregate away goals and supplied penalty winner") {
            var completed = try facts(t,state)
            let ties = row(state,R.europeanCup)["ties"]!.array!, away = ties[1], penalty = ties[2]
            let w = try t.edit(completed.world) { w in
                var fs = w["fixtures"]!.array!
                for (tie,h1,a1,h2,a2) in [(away,0,1,1,2),(penalty,0,0,0,0)] {
                    let i = Int(tie["first_leg_fixture_index"]!.integer!), j = Int(tie["second_leg_fixture_index"]!.integer!)
                    var first = fs[i].object!, second = fs[j].object!
                    first["home_goals"] = .integer(Int64(h1)); first["away_goals"] = .integer(Int64(a1)); second["home_goals"] = .integer(Int64(h2)); second["away_goals"] = .integer(Int64(a2))
                    if tie == penalty { second["winner_club_key"] = tie["team_b"]! }
                    fs[i] = .object(first); fs[j] = .object(second)
                }
                w["fixtures"] = .array(fs)
            }
            completed = try LocalEuropeanCompetitionState(world:w,competitionOrder:order)
            let before = completed.world, advanced = try R.advanceCompletedStages(state:completed)
            let resolved = row(advanced,R.europeanCup)["completed_stages"]!.array![0]["ties"]!.array!
            try t.check(resolved[0]["resolved_by"] == .string("aggregate"),"actual aggregate resolution")
            try t.check(resolved[1]["resolved_by"] == .string("away-goals") && resolved[1]["winner_club_key"] == away["team_a"],"away goals determine actual tie winner")
            try t.check(resolved[2]["resolved_by"] == .string("penalties") && resolved[2]["winner_club_key"] == penalty["team_b"],"existing decider winner preserved")
            let second = Int(penalty["second_leg_fixture_index"]!.integer!)
            try t.check(advanced.world.state["fixtures"]!.array![second]["penalty_winner_club_key"] == penalty["team_b"],"resolved second leg annotated")
            for name in names { try t.check(row(advanced,name)["round"] == .integer(2) && indexes(advanced,name).count == 16,"actual round two appended") }
            try t.check(completed.world == before,"completion caller unchanged")
            try retainPast(t,completed,advanced); state = advanced
        }
        try t.test("015 repeat with unplayed next round cannot append a second round two") {
            try t.check(try R.advanceCompletedStages(state:state) == state,"stage repeat is idempotent")
        }
        try t.test("015 round two actually creates two four-club six-day groups") {
            let played = try facts(t,state), advanced = try R.advanceCompletedStages(state:played)
            let groups = row(advanced,R.europeanCup)["groups"]!.array!, ids = indexes(advanced,R.europeanCup)
            try t.check(row(advanced,R.europeanCup)["stage"] == .string("group-phase") && groups.count == 2,"rounds to real group stage")
            try t.check(groups.allSatisfy{$0["clubs"]?.array?.count == 4 && $0["fixture_indexes"]?.array?.count == 12},"two complete home/away groups")
            try t.check(ids.count == 24 && Set(ids).count == 24,"twenty-four new group fixtures")
            let dates = Set(ids.map{advanced.world.state["fixtures"]!.array![$0]["date"]!.string!})
            try t.check(dates == ["2026-11-04","2026-11-18","2026-12-02","2026-12-16","2027-01-13","2027-01-27"],"six actual group matchdays")
            try retainPast(t,played,advanced); state = advanced
        }
        try t.test("015 group date repair respects matchday and leaves played row unchanged") {
            let ids = indexes(state,R.europeanCup)
            var w = try t.patch(state.world,["fixtures",String(ids[0]),"date"],.string("1990-01-01"))
            w = try t.patch(w,["fixtures",String(ids[1]),"home_goals"],.integer(0)); w = try t.patch(w,["fixtures",String(ids[1]),"away_goals"],.integer(0)); w = try t.patch(w,["fixtures",String(ids[1]),"date"],.string("1990-02-02"))
            let repaired = try R.initialize(state:LocalEuropeanCompetitionState(world:w,competitionOrder:order))
            try t.check(repaired.world.state["fixtures"]!.array![ids[0]]["date"] == .string("2026-11-04"),"group matchday repaired")
            try t.check(repaired.world.state["fixtures"]!.array![ids[1]] == w.state["fixtures"]!.array![ids[1]],"played group row exact")
        }
        try t.test("015 equal group sporting keys use supplied group order not club-key sort") {
            var played = try facts(t,state)
            let w = try t.edit(played.world) { w in
                var all = w["european_competitions"]!.object!, cup = all[R.europeanCup]!.object!, groups = cup["groups"]!.array!
                for i in groups.indices { var g = groups[i].object!; g["clubs"] = .array(g["clubs"]!.array!.sorted{$0.integer! > $1.integer!}); groups[i] = .object(g) }
                cup["groups"] = .array(groups); all[R.europeanCup] = .object(cup); w["european_competitions"] = .object(all)
            }
            played = try LocalEuropeanCompetitionState(world:w,competitionOrder:order)
            let advanced = try R.advanceCompletedStages(state:played), completedGroups = row(advanced,R.europeanCup)["groups"]!.array!
            for group in completedGroups {
                let table = group["table"]!.array!, clubs = group["clubs"]!.array!
                try t.check(table.map{$0["club_key"]!} == clubs,"all-six-draw stable order remains descending supplied club order")
                try t.check(table.allSatisfy{$0["played"] == .integer(6) && $0["drawn"] == .integer(6) && $0["points"] == .integer(6)},"actual six-draw group records")
            }
            let final = advanced.world.state["fixtures"]!.array![indexes(advanced,R.europeanCup)[0]]
            try t.check(final["home_club_key"] == completedGroups[0]["clubs"]!.array![0] && final["away_club_key"] == completedGroups[1]["clubs"]!.array![0],"actual stable group winners enter final")
            try t.check(final["date"] == .string("2027-03-13") && final["neutral_venue"] == .bool(true) && final["home_goals"] == .null,"new neutral final initially unplayed")
            try retainPast(t,played,advanced); state = advanced
        }
        try t.test("015 European neutral final records supplied winner while other cups continue") {
            let played = try facts(t,state), finalIndex = indexes(played,R.europeanCup)[0], winner = played.world.state["fixtures"]!.array![finalIndex]["away_club_key"]!
            let advanced = try R.advanceCompletedStages(state:played)
            try t.check(row(advanced,R.europeanCup)["winner"] == winner && indexes(advanced,R.europeanCup).isEmpty,"European final completed")
            let cwc = advanced.world.state["fixtures"]!.array![indexes(advanced,R.cupWinnersCup)[0]]
            try t.check(row(advanced,R.cupWinnersCup)["stage"] == .string("final") && cwc["date"] == .string("2027-01-27") && cwc["neutral_venue"] == .bool(true),"Cup Winners neutral final genuinely scheduled")
            try t.check(row(advanced,R.uefaCup)["round"] == .integer(5) && indexes(advanced,R.uefaCup).count == 2,"UEFA two-leg final genuine round five")
            try retainPast(t,played,advanced); state = advanced
        }
        try t.test("015 Cup Winners final and UEFA final close without duplicate schedules") {
            let played = try facts(t,state), advanced = try R.advanceCompletedStages(state:played)
            for name in names { try t.check(row(advanced,name)["winner"]?.integer != nil && indexes(advanced,name).isEmpty,"actual terminal winner: \(name)") }
            try t.check(try R.advanceCompletedStages(state:advanced) == advanced,"completed competitions no-op")
            try retainPast(t,played,advanced); state = advanced
        }
        try t.test("015 holders lead next fields uniquely and real prepared entrants are consumed") {
            let prepared = try R.prepareNextSeason(state:state), fields = prepared.world.state["next_european_entrants"]!.object!
            for name in names { try t.check(fields[name]?.array?.first == row(state,name)["winner"],"actual holder prioritized: \(name)") }
            let all = fields.values.flatMap{$0.array!}
            try t.check(all.count == 96 && Set(all.compactMap(\.integer)).count == 96,"holders not duplicated between competitions")
            let next = try t.edit(prepared.world) { w in
                var calendar = w["calendar"]!.object!; calendar["season"] = .integer(2); w["calendar"] = .object(calendar)
                w["fixtures"] = .array([]); w.removeValue(forKey:"european_competitions")
            }
            let initializedNext = try R.initialize(state:LocalEuropeanCompetitionState(world:next,competitionOrder:[]))
            try t.check(initializedNext.world.state["next_european_entrants"] == nil,"prepared entrants consumed exactly once")
            for name in names { try t.check(row(initializedNext,name)["entrants"] == fields[name],"initialization uses actual prepared field") }
            try t.check(initializedNext.world.state["fixtures"]!.array![0]["date"] == .string("2027-09-02"),"next season source dates")
        }
    }
}
