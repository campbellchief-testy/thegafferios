import Foundation

enum SeasonRolloverAnnualTests {
    typealias V=DomainValue
    typealias F=SeasonFlowFixtures056
    static func ensured(_ world:LocalWorldState,_ t:BackendDomainTestSupport)throws->LocalWorldState {var c=LocalLivingCareer(world:world,catalogue:t.catalogue);try c.ensure();return try c.snapshot()}
    static func run(_ t:BackendDomainTestSupport)throws {
        let fixture=try F.derivedClosed(t,pendingLeague:true),input=fixture.world,before=input
        try t.check(input.state["calendar"]?["stage"] != .string("season-complete-v2"),"positive complete not an already-completed no-op")
        try t.check(input.state["fixtures"]!.array!.filter{$0["home_goals"] == .null}.count==1,"one actual unplayed league control")
        print("INPUT real complete call with one unplayed league fixture plus real playoff tournaments")
        let completed=try LocalSeasonRuntime.complete(state:F.ordered(input),cupOrder:F.cups)
        try t.test("028 positive complete computes remaining fixture playoffs honours and end marker") {
            try t.check(completed.state.world.state["fixtures"]!.array![fixture.leagueIndex]["home_goals"]?.integer != nil,"remaining actual kernel fixture scored")
            try t.check(completed.state.world.state["fixtures"]!.array!.allSatisfy{$0["home_goals"] != .null},"no unplayed fixtures remain")
            try t.check(completed.state.world.state["calendar"]?["stage"] == .string("season-complete-v2") && completed.state.world.state["calendar"]?["week"] == .integer(52),"actual completion marker/week")
            for name in ["Championship","League One","League Two"]{try t.check(completed.state.world.state["playoffs"]?[name]?.integer != nil,"real playoff winner \(name)")}
            try t.check(completed.state.world.state["national_exchange"]?["promoted"]?.integer != nil,"actual national selection")
            try t.check(completed.cupOrder==F.cups && completed.state.competitionOrder==F.europe,"033 reverse order propagated through positive complete")
            try t.check(input==before,"complete caller immutable")
        }
        print("INPUT actual completed native output to positive rollover")
        let rolled=try LocalSeasonRuntime.rollover(state:completed.state,cupOrder:completed.cupOrder),w=rolled.state.world.state
        try t.test("028033 positive rollover rebuilds calendar and retains reset movement tables") {
            try t.check(w["calendar"]?["season"] == .integer(2) && w["calendar"]?["week"] == .integer(1) && w["calendar"]?["stage"] == .string("preseason-weeks"),"new season real phase")
            try t.check(w["divisions"]!.array!.allSatisfy{$0["clubs"]?.array?.count==16},"all five divisions remain16")
            for name in ["Premier League","Euro Super League"]{try t.check(w["fixtures"]!.array!.filter{$0["competition"] == .string(name)}.count==240,"rebuilt240 league schedule")}
            func rowsByKey(_ value:V?)throws->[String:V] {
                if let rows=value?.array { return Dictionary(uniqueKeysWithValues:rows.enumerated().map{(String($0.offset),$0.element)}) }
                if let rows=value?.object { return rows }
                throw BackendDomainTestFailure(description:"tables must retain a valid array or keyed-map shape")
            }
            let oldRows=try rowsByKey(completed.state.world.state["tables"]),newRows=try rowsByKey(w["tables"])
            let memberKeys=w["divisions"]!.array!.flatMap{$0["clubs"]!.array!}.map{String($0.integer!)}
            try t.check(Set(newRows.keys)==Set(oldRows.keys).union(memberKeys),"only missing current-division rows are added; all old rows retained")
            for (key,row) in newRows {
                let zero:V = .object(["club_key":row["club_key"]!,"played":.integer(0),"won":.integer(0),"drawn":.integer(0),"lost":.integer(0),"goals_for":.integer(0),"goals_against":.integer(0),"points":.integer(0)])
                try t.check(row==zero && row["club_key"] == .integer(Int64(key)!),"every retained or source-created row reset without stale rank")
            }
            let promoted=w["national_exchange"]!["promoted"]!.integer!,relegated=w["national_exchange"]!["relegated"]!.integer!
            try t.check(newRows[String(promoted)] != nil && newRows[String(relegated)] != nil,"actual promoted and relegated rows both retained")
            try t.check(w["calendar"]?["friendly_opponents"]?.array?.count==4 && w["calendar"]?["friendly_results"] == .array([]),"new preseason programme")
            try t.check(w["match_reports"] == .array([]),"old current reports reset")
            try t.check(rolled.cupOrder==F.cups,"existing reverse domestic order retained")
            try t.check(rolled.state.competitionOrder==["European Cup","Cup Winners' Cup","UEFA Cup"],"removed Europe map reinitialized in actual source order")
            try t.check(w["players"]!.array!.map{$0["age"]!}==completed.state.world.state["players"]!.array!.map{$0["age"]!},"rollover does not secretly execute annual aging")
            try t.check(w["economy"]==completed.state.world.state["economy"],"rollover is not weekly or annual funding")
        }
        var champion=try F.derivedClosed(t).world
        champion=try t.patch(champion,["calendar","stage"],.string("close-season"));champion=try t.patch(champion,["tables","0","rank"],.integer(1))
        champion=try t.patch(champion,["living","board","appointment_matches_played"],.integer(10));champion=try t.patch(champion,["economy","cash_minor_units"],.integer(0));champion=try t.patch(champion,["economy","transfer_budget_minor_units"],.integer(1));champion=try t.patch(champion,["economy","wage_budget_minor_units"],.integer(1))
        let history=(0..<100).map{i in V.object(["season":.integer(0),"club_name":.string("Historical Unit Club"),"position":.integer(1),"points":.integer(0),"ordinal":.integer(Int64(i))])}
        champion=try t.patch(champion,["living","manager","history"],.array(history));champion=try t.patch(champion,["cups","League Cup","winner"],.integer(0));champion=try ensured(champion,t)
        try t.check(champion.state["living"]?["manager"]?["status"] == .string("employed") && champion.state["living"]?["board"]?["appointment_matches_played"] == .integer(10),"real ensure retained champion/grace eligibility")
        try t.check(champion.state["tables"]!.array![0]["rank"] == .integer(1) && champion.state["clubs"]!.array![0]["reputation"] == .string("World"),"real champion rank and guaranteed rich-reputation allocation input")
        let annual=try LocalLivingAnnualLifecycle.advanceSeason(state:F.ordered(champion),cupOrder:F.cups,catalogue:t.catalogue),last=annual.world.state["living"]!["manager"]!["history"]!.array!.last!
        try t.test("030 annual real honour grace history and funded allocation branches") {
            try t.check(last["honours"] == .array([.string("Premier League"),.string("League Cup"),.string("FA Cup")]),"actual explicit honour order")
            try t.check(last["board_grace_matches"] == .integer(10) && annual.world.state["living"]?["board"]?["season_grace_through_match"] == .integer(20),"earned ten-match grace from actual appointment10")
            try t.check(annual.world.state["living"]?["manager"]?["history"]?.array?.count==100 && last["season"] == .integer(1),"annual history suffix100 includes new season")
            let e=annual.world.state["economy"]!
            try t.check(e["budget_review"]?["season"] == .integer(2) && e["budget_review"]?["transfer_allocation_funded"] == .bool(true),"actual next-year allocation reviewed")
            try t.check(e["budget_review"]?["transfer_allocation_decision"] == .string("chairman-cash-injection"),"actual funded zero-cash World club branch")
            try t.check(e["cash_minor_units"]==e["transfer_budget_minor_units"] && e["transfer_budget_minor_units"]!.integer!>1,"actual allocation and cash agree")
            try t.check(e["wage_budget_minor_units"]==e["base_wage_budget_minor_units"],"base wage allowance replaced")
            try t.check(annual.world.state["calendar"]?["season"] == .integer(1),"annual not rollover")
        }
        let retirement=try t.edit(champion){w in
            w["players"] = .array(w["players"]!.array!.map{v in var p=v.object!,c=p["contract"]!.object!;p["age"] = .integer(22);p["retiring_this_season"] = .bool(false);c["youth_contract"] = .bool(false);p["contract"] = .object(c);if p["player_key"] == .integer(0) || p["player_key"] == .integer(20){p["age"] = .integer(38);p["retiring_this_season"] = .bool(true)};return .object(p)})
            w["season_statistics"] = .object(["clubs":.array([]),"players":.object(["0":.object(["appearances":.integer(10),"substitute_appearances":.integer(3),"goals":.integer(4),"assists":.integer(2),"rating_total_tenths":.integer(725)])])])
        }
        let retired=try LocalLivingAnnualLifecycle.advanceSeason(state:F.ordered(retirement),cupOrder:F.cups,catalogue:t.catalogue)
        try t.test("030 own retirement snapshot and actual AI goalkeeper regeneration are nonvacuous") {
            try t.check(try LocalLivingAnnualLifecycle.retiresThisSeason(player:t.player(retirement,0)!) && (try LocalLivingAnnualLifecycle.retiresThisSeason(player:t.player(retirement,20)!)),"two explicit retirement preconditions")
            try t.check(t.player(retired.world,0)==nil && t.player(retired.world,20)==nil,"both retirees actually removed")
            let newborn=retired.world.state["players"]!.array!.filter{($0["player_key"]?.integer ?? 0)>3519}
            try t.check(newborn.count==1 && newborn[0]["club_key"] == .integer(1) && newborn[0]["age"] == .integer(16) && newborn[0]["position"] == .string("Goalkeeper"),"AI GK replaced, employed human not silently regenerated")
            try t.check(newborn[0]["registered"] == .bool(true) && newborn[0]["contract"]?["youth_contract"] == .bool(true) && newborn[0]["name"]!.string!.rangeOfCharacter(from:.decimalDigits)==nil,"real named registered youth profile")
            let snapshot=retired.world.state["living"]!["manager"]!["history"]!.array!.last!["squad_snapshot"]!.array!.first{$0["name"]==t.player(retirement,0)?["name"]}!
            try t.check(snapshot["age"] == .integer(38) && snapshot["stats"] == .array([.integer(10),.integer(3),.integer(4),.integer(2),.integer(73)]),"retirement keeps completed squad statistics and half-away average")
            try t.check(retirement.state["players"]?.array?.count==3520,"annual caller retains original population")
        }
        let lower=try LocalWorldFactory(bundle:t.bundle).create(baseSeed:42,humanClubName:"Crewe Alexandra",country:"England"),normalized=try F.normalized(lower,t),human=Int(normalized.state["human_club_key"]!.integer!)
        let vacancy=normalized.state["clubs"]!.array!.first{$0["division"] == .string("League Two") && $0["club_key"] != .integer(Int64(human))}!["name"]!
        var doomed=try t.patch(normalized,["tables",String(human),"rank"],.integer(16));doomed=try t.patch(doomed,["living","manager","reputation_scores"],.object(["results":.integer(200),"transfers":.integer(100),"development":.integer(100),"infrastructure":.integer(100)]));doomed=try t.patch(doomed,["living","vacancies"],.array([.object(["club_name":vacancy,"status":.string("open"),"opened_tick":.integer(0)])]));doomed=try t.patch(doomed,["living","board","season_grace_through_match"],.integer(1000));doomed=try ensured(doomed,t)
        try t.check(doomed.state["clubs"]!.array![human]["division"] == .string("League Two") && doomed.state["tables"]!.array![human]["rank"] == .integer(16),"real ensure retained mandatory relegation input")
        try t.check(doomed.state["living"]?["vacancies"]?.array?.contains{$0["club_name"]==vacancy && $0["status"] == .string("open")}==true,"real normalization retained the designated recovery vacancy")
        let sacked=try LocalLivingAnnualLifecycle.advanceSeason(state:t.europe(doomed),cupOrder:t.cups(doomed),catalogue:t.catalogue)
        try t.test("030 mandatory annual dismissal restores finances replacement news and recovery") {
            let living=sacked.world.state["living"]!
            try t.check(living["manager"]?["status"] == .string("unemployed") && living["manager"]?["club_name"] == .null,"real mandatory dismissal")
            try t.check(living["board"]?["season_grace_through_match"]==nil,"old grace cannot block mandatory dismissal")
            try t.check(living["manager_news"]!.array!.contains{$0["type"] == .string("dismissal") && $0["replacement_manager"]?.string != nil},"real replacement news")
            try t.check(sacked.world.state["economy"]?["ledger"]?.array?.contains{$0["category"] == .string("board-recapitalisation")}==true,"actual board financial restoration occurred")
            try t.check(living["job_search"]?["recovery_club_name"]==vacancy,"eligible derived real lower-league vacancy selected")
            try t.check(living["manager"]?["employment_history"]?.array?.last?["departure"] == .string("sacked"),"actual employment closure")
        }
    }
}
