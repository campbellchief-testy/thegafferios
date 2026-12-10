import Foundation

/// Explicit derived historical inputs. These are NOT simulated season outcomes or expected outputs.
internal enum SeasonFlowFixtures056 {
    typealias V=DomainValue
    static let cups=["League Cup","FA Cup"]
    static let europe=["UEFA Cup","European Cup","Cup Winners' Cup"]
    static func normalized(_ input:LocalWorldState,_ t:BackendDomainTestSupport)throws->LocalWorldState {
        var career=LocalLivingCareer(world:input,catalogue:t.catalogue);try career.ensure()
        return try LocalEconomyCommands.apply(state:t.economy(career.snapshot()),command:.removeShortlistPlayer(key:"absent-fixture-preparation")).world
    }
    static func derivedClosed(_ t:BackendDomainTestSupport,pendingLeague:Bool=false,catchup:Bool=false)throws->(world:LocalWorldState,leagueIndex:Int,cpuIndex:Int?) {
        let prepared=try normalized(t.base,t),fixtures=prepared.state["fixtures"]!.array!,human=prepared.state["human_club_key"]!
        let managed=fixtures.indices.filter{fixtures[$0]["competition"] == .string("Premier League") && (fixtures[$0]["home_club_key"]==human || fixtures[$0]["away_club_key"]==human)}
        let index=managed.max{fixtures[$0]["date"]!.string!<fixtures[$1]["date"]!.string!}!
        let cpu=catchup ? fixtures.indices.first{fixtures[$0]["competition"] == .string("Premier League") && fixtures[$0]["home_club_key"] != human && fixtures[$0]["away_club_key"] != human && fixtures[$0]["date"]!.string!<fixtures[index]["date"]!.string!}:nil
        let pending:Set<Int>=Set((pendingLeague ? [index]:[])+(cpu.map{[$0]} ?? []))
        let w=try t.edit(prepared){w in
            w["fixtures"] = .array(fixtures.enumerated().map{i,value in var f=value.object!;f["home_goals"] = pending.contains(i) ? .null:.integer(0);f["away_goals"] = pending.contains(i) ? .null:.integer(0);f["winner_club_key"] = pending.contains(i) || f["knockout"] != .bool(true) ? .null:f["home_club_key"];return .object(f)})
            var tables=w["tables"]!.array!
            // Standings INPUT for the explicitly supplied all-draw league history, not a ranking oracle.
            for i in tables.indices {var row=tables[i].object!;let key=row["club_key"]!,missing=pending.filter{fixtures[$0]["home_club_key"]==key || fixtures[$0]["away_club_key"]==key}.count;row["played"] = .integer(Int64(30-missing));row["drawn"] = .integer(Int64(30-missing));row["won"] = .integer(0);row["lost"] = .integer(0);row["points"] = .integer(Int64(30-missing));row["goals_for"] = .integer(0);row["goals_against"] = .integer(0);row["rank"] = .integer(Int64(i%16+1));tables[i] = .object(row)}
            w["tables"] = .array(tables)
            var calendar=w["calendar"]!.object!;calendar["stage"] = .string("league");calendar["tick"] = .integer(49);calendar["week"] = .integer(30);w["calendar"] = .object(calendar)
            var cs=w["cups"]!.object!;for name in cups{var c=cs[name]!.object!;c["winner"] = .integer(name=="FA Cup" ? 0:16);c["fixture_indexes"] = .array([]);cs[name] = .object(c)};w["cups"] = .object(cs)
            var es=w["european_competitions"]!.object!;for(name,key)in [("European Cup",64),("Cup Winners' Cup",65),("UEFA Cup",66)]{var c=es[name]!.object!;c["winner"] = .integer(Int64(key));c["fixture_indexes"] = .array([]);es[name] = .object(c)};w["european_competitions"] = .object(es)
            w["match_reports"] = .array([]);w["season_statistics"] = .object(["clubs":.array([]),"players":.array([])])
            var living=w["living"]!.object!,board=living["board"]!.object!;board["appointment_matches_played"] = .integer(0);board["appointment_grace_matches"] = .integer(20);living["board"] = .object(board);w["living"] = .object(living)
        }
        return(w,index,cpu)
    }
    static func ordered(_ w:LocalWorldState)throws->LocalEuropeanCompetitionState {try LocalEuropeanCompetitionState(world:w,competitionOrder:europe)}
    static func finalInput(_ t:BackendDomainTestSupport,competition:String,home:Int,away:Int)throws->(world:LocalWorldState,index:Int) {
        let closed=try derivedClosed(t),index=closed.world.state["fixtures"]!.array!.count
        var w=try t.edit(closed.world){w in
            var fs=w["fixtures"]!.array!;fs.append(.object(["competition":.string(competition),"round":.integer(competition=="FA Cup" ? 7:4),"date":.string(competition=="FA Cup" ? "2027-03-06":"2027-03-13"),"home_club_key":.integer(Int64(home)),"away_club_key":.integer(Int64(away)),"home_goals":.null,"away_goals":.null,"winner_club_key":.null,"knockout":.bool(true),"is_final":.bool(true)]));w["fixtures"] = .array(fs)
            if competition=="FA Cup"{var cups=w["cups"]!.object!,c=cups[competition]!.object!;c["winner"] = .null;c["current_round"] = .integer(7);c["fixture_indexes"] = .array([.integer(Int64(index))]);c["byes"] = .array([]);cups[competition] = .object(c);w["cups"] = .object(cups)}
            else{var europe=w["european_competitions"]!.object!,c=europe[competition]!.object!;c["winner"] = .null;c["stage"] = .string("final");c["round"] = .integer(4);c["fixture_indexes"] = .array([.integer(Int64(index))]);c["ties"] = .array([]);europe[competition] = .object(c);w["european_competitions"] = .object(europe)}
        }
        w=try t.patch(w,["economy","market_tick"],.integer(7))
        return(w,index)
    }
}

@main enum BackendSeasonFlowTests056 {
    static func main()throws {
        setbuf(stdout,nil)
        guard (3...4).contains(CommandLine.arguments.count)else{throw BackendDomainTestFailure(description:"usage: season-flow-tests world-input country-input [all|season|managed|finals|interval]")}
        let group=CommandLine.arguments.count==4 ? CommandLine.arguments[3]:"all"
        guard ["all","season","managed","finals","interval"].contains(group)else{throw BackendDomainTestFailure(description:"unknown season unit group")}
        let t=try BackendDomainTestSupport(bundleURL:URL(fileURLWithPath:CommandLine.arguments[1]),catalogueURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        if group=="all" || group=="season"{try SeasonRolloverAnnualTests.run(t)}
        if group=="all" || group=="managed"{try CompetitiveManagedIntervalTests.managed(t)}
        if group=="all" || group=="finals"{try CompetitiveManagedIntervalTests.finals(t)}
        if group=="all" || group=="interval"{try CompetitiveManagedIntervalTests.interval(t)}
        print(String(data:try JSONSerialization.data(withJSONObject:["status":"PASS","group":group,"checks":t.checks,"cases":t.cases,"PHP_comparison":false],options:[.sortedKeys]),encoding:.utf8)!)
    }
}
