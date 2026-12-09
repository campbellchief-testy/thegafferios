import Foundation

@main struct HumanBoardAssessmentTests {
    typealias V=LocalJSONValue
    typealias API=LocalHumanBoardAssessment
    static var checks=0
    static var names:[String]=[]
    enum TestFailure:Error{case failed(String)}
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func check(_ value:@autoclosure () throws->Bool,_ label:String)throws{guard try value() else{throw TestFailure.failed(label)};checks+=1}
    static func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState{var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))}
    static func living(_ w:inout [String:V],_ body:(inout [String:V])->Void){var l=w["living"]!.object!;body(&l);w["living"] = .object(l)}
    static func board(_ w:inout [String:V],_ body:(inout [String:V])->Void){living(&w){l in var b=l["board"]!.object!;body(&b);l["board"] = .object(b)}}
    static func manager(_ w:inout [String:V],_ body:(inout [String:V])->Void){living(&w){l in var m=l["manager"]!.object!;body(&m);l["manager"] = .object(m)}}
    static func calendar(_ w:inout [String:V],_ body:(inout [String:V])->Void){var c=w["calendar"]!.object!;body(&c);w["calendar"] = .object(c)}
    static func table(_ w:inout [String:V],_ key:Int,_ body:(inout [String:V])->Void){var rows=w["tables"]!.array!,r=rows[key].object!;body(&r);rows[key] = .object(r);w["tables"] = .array(rows)}
    static func economy(_ w:inout [String:V],_ body:(inout [String:V])->Void){var e=w["economy"]!.object!;body(&e);w["economy"] = .object(e)}
    static func fixture(home:Int=0,away:Int=1,hg:V = .integer(0),ag:V = .integer(1),competition:String="Premier League",leg:V?=nil,winner:V?=nil,date:String="2026-09-05")->V {
        var f:[String:V] = ["home_club_key":n(home),"away_club_key":n(away),"home_goals":hg,"away_goals":ag,"competition":.string(competition),"date":.string(date)]
        f["leg"]=leg;f["winner_club_key"]=winner;return .object(f)
    }
    static func run(_ w:LocalWorldState,_ catalogue:LocalCountryCatalogue,week:Int?=nil)throws->API.Result{
        let before=w;let result=try API.assessAfterMatch(world:w,catalogue:catalogue,matchWeek:week);try check(before == w,"caller immutable on success");return result
    }
    static func b(_ result:API.Result)->V{result.world.state["living"]!["board"]!}
    static func failure(_ expected:API.Failure,_ w:LocalWorldState,_ c:LocalCountryCatalogue)throws{
        let original=w
        do{_=try API.assessAfterMatch(world:w,catalogue:c)}catch let e as API.Failure{try check(e == expected,"exact typed \(expected)");try check(w == original,"caller unchanged on throw");return};throw TestFailure.failed("expected \(expected)")
    }
    static func main()throws{
        setbuf(stdout,nil)
        let args=CommandLine.arguments,countries=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        let generated=try LocalWorldFactory(bundle:GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))).create(baseSeed:90210,humanClubName:"Human Unit FC")
        // Explicitly derived compact native unit world, retaining actual generated player/club profiles.
        let small=try edit(generated){w in
            var cs=Array(w["clubs"]!.array!.prefix(6));for i in cs.indices{var c=cs[i].object!;c["strength"]=n(200-i*10);c["reputation"] = .string("Regional");var p=c["chairman_profile"]!.object!;p["patience"]=n(55);c["chairman_profile"] = .object(p);cs[i] = .object(c)};w["clubs"] = .array(cs)
            w["players"] = .array(w["players"]!.array!.filter{($0["club_key"]?.integer ?? 999)<6})
            w["divisions"] = .array([.object(["name":.string("Premier League"),"country":.string("England"),"clubs":.array((0..<6).map(n))])])
            w["tables"] = .array((0..<6).map{.object(["club_key":n($0),"rank":n($0+1),"played":n(10),"points":n(30-$0)])})
            w["fixtures"] = .array([fixture()]);w["active_fixture_index"]=n(0);w["cups"] = .object([:]);w["european_competitions"] = .object([:])
            calendar(&w){$0["season"]=n(1);$0["week"]=n(10);$0["tick"]=n(10)}
        }
        names=small.state["clubs"]!.array!.map{$0["name"]!.string!}
        var initial=LocalLivingCareer(world:small,catalogue:countries);try initial.ensure();let base=try initial.snapshot()
        let first=try run(small,countries)
        try check(b(first)["appointment_matches_played"] == n(1),"real ensure initializes before first assessment")
        try check(first.world.state["living"]?["unemployed_managers"]?.array?.count == 21,"actual pool initialized")
        try check(first.world.state["living"]?["narrative"]?["current"]?["result"] == .string("loss"),"real narrative called")
        let normalizedUnemployed=try run(edit(base){w in manager(&w){$0["status"] = .string("unemployed")};board(&w){$0["warning"] = .string("Victory has earned a stay of execution. Legacy")}},countries)
        try check(normalizedUnemployed.review == nil && b(normalizedUnemployed)["warning"] == .string("Legacy"),"ensure runs before unemployed early return")
        try check(b(normalizedUnemployed)["appointment_matches_played"] == n(0),"unemployed does not assess")
        let staleDismissal=try run(edit(base){w in board(&w){$0["dismissed"] = .bool(true)}},countries)
        try check(b(staleDismissal)["dismissed"] == .bool(false) && b(staleDismissal)["appointment_matches_played"] == n(1),"employed stale dismissal normalized before check")
        let capped=try run(edit(base){w in board(&w){$0["appointment_matches_played"]=n(65535);$0["confidence"]=n(100)}},countries)
        try check(b(capped)["appointment_matches_played"] == n(65535),"appointment counter capped")
        let earned=try edit(base){w in board(&w){$0["season_grace_through_match"]=n(1);$0["performance_review"] = .object(["due":n(10),"backed":.bool(true)]);$0["warning"] = .string("old")}}
        let ordinary=try run(base,countries),protected=try run(earned,countries)
        try check(b(ordinary)["last_assessment"] == n(-4) && b(protected)["last_assessment"] == n(-4),"ceil source scaling concrete small negative")
        try check(protected.review == nil && b(protected)["warning"] == .null && b(protected)["performance_review"] != nil,"grace clears warning but preserves existing review")
        try check(b(protected)["assessment"]?["explanation"] == .string("The board considers the league objective, the wider record and recent form."),"grace explanation")
        let twice=try run(ordinary.world,countries)
        try check(b(twice)["appointment_matches_played"] == n(2),"nonidempotent appointment increment")
        try check(twice.world.state["living"]?["narrative"]?["history"]?.array?.count == 2,"nonidempotent narrative append")
        let override=try run(base,countries,week:51)
        try check(b(override)["assessment"]?["week"] == n(51) && override.world.state["calendar"] == base.state["calendar"],"matchWeek affects assessment not calendar")
        let neutral=try run(edit(base){$0["active_fixture_index"] = .string("0")},countries)
        try check(b(neutral)["last_match_assessment"]?["change"] == n(0) && b(neutral)["appointment_matches_played"] == n(1),"invalid active gives neutral match but board still assesses")
        let unplayed=try run(edit(base){$0["fixtures"] = .array([fixture(hg:.null,ag:.null)])},countries)
        try check(b(unplayed)["last_match_assessment"]?["reason"] == .null,"unplayed neutral")
        let originalOrder=try edit(base){w in w["fixtures"] = .array([fixture()]+(0..<5).map{fixture(hg:n(2),ag:n(0),date:$0 == 0 ? "2030-01-01":"2020-01-01")})}
        let goodForm=try run(originalOrder,countries)
        try check(b(goodForm)["assessment"]?["recent_points"] == n(15),"last five league rows in original order")
        try check(b(goodForm)["last_assessment"] == n(3),"positive source scaling")
        let targetInput=try edit(base){w in living(&w){l in var narrative=l["narrative"]!.object!;narrative["expectations"] = .array([.object(["category":.string("league"),"target_rank":n(5)])]);l["narrative"] = .object(narrative)}}
        var targetNormalization=LocalLivingCareer(world:targetInput,catalogue:countries);try targetNormalization.ensure()
        try check(try targetNormalization.snapshot().state["living"]?["board"]?["expectations"]?.array?.first?["target_rank"] == n(5),"labelled narrative target survives genuine ensure")
        let target=try run(targetInput,countries)
        try check(b(target)["expected_league_position"] == n(5),"actual expectation target takes priority")
        let objectiveInput=try edit(base){w in
            living(&w){l in var narrative=l["narrative"]!.object!;narrative["expectations"] = .array([]);l["narrative"] = .object(narrative)}
            board(&w){$0.removeValue(forKey:"appointment_context");$0["objective"] = .string("Avoid relegation")}
        }
        var objectiveNormalization=LocalLivingCareer(world:objectiveInput,catalogue:countries);try objectiveNormalization.ensure()
        let normalizedObjective=try objectiveNormalization.snapshot().state["living"]!["board"]!
        try check(normalizedObjective["objective"] == .string("Avoid relegation") && normalizedObjective["expectations"]?.array == [],"labelled no-league-expectation objective survives genuine ensure")
        let objective=try run(objectiveInput,countries)
        try check(b(objective)["expected_league_position"] == n(3),"objective target source fallback")
        let rival=try edit(base){w in var cs=w["clubs"]!.array!;var a=cs[0].object!,b=cs[1].object!;a["name"] = .string("Liverpool");a["strength"]=n(200);b["name"] = .string("Manchester Utd");b["strength"]=n(188);cs[0] = .object(a);cs[1] = .object(b);w["clubs"] = .array(cs);w["fixtures"] = .array([fixture(hg:n(0),ag:n(5),competition:"European Cup",leg:n(2),winner:n(1))])}
        let stacked=try run(rival,countries),m=b(stacked)["last_match_assessment"]!
        try check(m["change"] == n(-25),"European elimination rivalry humiliation stack")
        try check(m["reason"] == .string("European defeat below expectations; Eliminated from Europe; Deep-rival defeat; Humiliating defeat against weaker opposition"),"source reason order")
        try check(m["european"] == .bool(true) && m["deep_rival"] == .bool(true) && m["severe_upset"] == .bool(true),"stack flags")
        for (margin,penalty) in [(3,-16),(4,-23),(5,-25)] {
            let result=try run(edit(rival){$0["fixtures"] = .array([fixture(hg:n(0),ag:n(margin),competition:"European Cup",leg:n(2),winner:n(1))])},countries)
            try check(b(result)["last_match_assessment"]?["change"] == n(penalty),"severe upset margin \(margin)")
        }
        for f in [fixture(hg:n(0),ag:n(1),competition:"European Cup",leg:.string("2"),winner:n(1)),fixture(hg:n(0),ag:n(1),competition:"European Cup",leg:n(2),winner:.string("1"))] {
            let result=try run(edit(base){$0["fixtures"] = .array([f])},countries)
            try check(b(result)["last_match_assessment"]?["reason"]?.string?.contains("Eliminated") == false,"strict leg/winner rejects string elimination")
        }
        for difference in [-12,-11,11,12] {
            let w=try edit(base){w in var cs=w["clubs"]!.array!;var a=cs[0].object!,o=cs[1].object!;a["strength"]=n(180+difference);o["strength"]=n(180);cs[0] = .object(a);cs[1] = .object(o);w["clubs"] = .array(cs);w["fixtures"] = .array([fixture(hg:n(1),ag:n(1),competition:"Cup Winners' Cup")])}
            let output=try run(w,countries)
            try check(b(output)["last_match_assessment"]?["change"] == n(difference == -12 ? 2:difference == 12 ? -2:0),"European strength threshold \(difference)")
        }
        let scaledOrdinary=try run(rival,countries)
        let scaledEarned=try run(edit(rival){w in board(&w){$0["season_grace_through_match"]=n(1)}},countries)
        try check(b(scaledEarned)["last_assessment"]!.integer! > b(scaledOrdinary)["last_assessment"]!.integer!,"earned-grace0.8 meaningfully dampens stacked negative")
        let winPenalty=try run(edit(base){$0["fixtures"] = .array([fixture(hg:n(1),ag:n(1),winner:n(0))])},countries)
        try check(b(winPenalty)["last_match_assessment"]?["won"] == .bool(true),"level score strict winner qualifies without knockout guard")
        let stringWinner=try run(edit(base){$0["fixtures"] = .array([fixture(hg:n(1),ag:n(1),winner:.string("0"))])},countries)
        try check(b(stringWinner)["last_match_assessment"]?["won"] == .bool(false),"string winner does not qualify")
        // Low confidence review sequence crossing the source 52-week rollover.
        let vulnerable=try edit(base){w in calendar(&w){$0["week"]=n(51)};board(&w){$0["confidence"]=n(0);$0["appointment_matches_played"]=n(30)}}
        let scheduled=try run(vulnerable,countries)
        try check(scheduled.review?.stage == .scheduled && scheduled.review?.season == 2 && scheduled.review?.week == 1,"scheduled rollover review")
        try check(scheduled.review?.detail == "The manager’s future will be reviewed after Week 1 of Season 2.","scheduled exact detail")
        let backed=try run(scheduled.world,countries,week:52)
        try check(backed.review?.stage == .backed && backed.review?.week == 1,"due-minus-one backed stage")
        try check(backed.review?.detail.hasPrefix("The chairman has given the manager a full vote of confidence.") == true,"backing announcement")
        let recoveredInput=try edit(backed.world){w in calendar(&w){$0["season"]=n(2);$0["week"]=n(1)};board(&w){$0["confidence"]=n(100)}}
        let cleared=try run(recoveredInput,countries)
        try check(cleared.review?.stage == .cleared && cleared.review?.season == 2 && cleared.review?.week == 1,"healthy announced review cleared")
        try check(b(cleared)["performance_review"] == nil && b(cleared)["warning"] == .null,"clear removes review/warning")
        let due=try edit(backed.world){w in calendar(&w){$0["season"]=n(2);$0["week"]=n(1)}}
        let dismissal=try run(due,countries)
        try check(dismissal.review == nil && dismissal.world.state["living"]?["manager"]?["status"] == .string("unemployed"),"due review actually dismisses without invented stage")
        let victoryDue=try edit(due){$0["fixtures"] = .array([fixture(hg:n(1),ag:n(1),winner:n(0))])}
        let deferred=try run(victoryDue,countries)
        try check(deferred.review?.stage == .deferred && deferred.review?.week == 2,"won due review deferred one week")
        try check(b(deferred)["assessment"]?["explanation"] == .string("The board considers the league objective, the wider record and recent form."),"deferred explanation")
        let afterDeferral=try run(edit(deferred.world){$0["fixtures"] = .array([fixture()])},countries,week:2)
        try check(afterDeferral.world.state["living"]?["manager"]?["status"] == .string("unemployed"),"later due loss genuinely dismisses")
        let overdueUnbacked=try run(edit(due){w in board(&w){$0["performance_review"] = .object(["due":n(1),"backed":.bool(false)])}},countries)
        try check(overdueUnbacked.review?.stage == .backed,"overdue unbacked review backs before dismissal branch")
        // Enrich a real due review with explicit financial/squad/history unit inputs.
        for (initial,expectedStage): (Int,API.Review.Stage?) in [(19,nil),(20,.cleared)] {
            let output=try run(edit(due){w in board(&w){$0["confidence"]=n(initial)}},countries)
            try check(output.review?.stage == expectedStage,"dismissal threshold15 versus16 after assessment")
        }
        for (initial,scheduled) in [(35,true),(36,false)] {
            let output=try run(edit(vulnerable){w in board(&w){$0["confidence"]=n(initial)}},countries)
            try check((output.review?.stage == .scheduled) == scheduled,"warning confidence31 versus32 after assessment")
        }
        let enriched=try edit(due){w in
            calendar(&w){$0["week"]=n(9)}
            w["players"] = .array(w["players"]!.array!.map{v in var p=v.object!;if p["club_key"] == n(0){p["age"]=n(25);p["squad_status"] = .string("reserve");var c=p["contract"]!.object!;c["weekly_wage_minor_units"]=n(100000);p["contract"] = .object(c)};return .object(p)})
            manager(&w){$0["employment_history"] = .array([.object(["club_name":.string(names[0]),"from_season":n(1),"to_season":.null]),.object(["club_name":.string(names[0]),"from_season":n(1),"to_season":.null])])}
            economy(&w){$0["cash_minor_units"]=n(-1);$0["transfer_budget_minor_units"]=n(1);$0["weekly_payroll_minor_units"]=n(123);$0["market_tick"]=n(77);$0["embargo"] = .bool(true);$0["pending_bids"] = .array([n(1)]);$0["free_agent_negotiations"] = .array([n(1)]);$0["ledger"] = .array((0..<105).map{.object(["old":n($0)])})}
        }
        let beforePool=enriched.state["living"]!["unemployed_managers"]!.array!,beforeAI=enriched.state["living"]!["ai_managers"]!.array!,fired=try run(enriched,countries,week:3),fw=fired.world.state,fe=fw["economy"]!,fm=fw["living"]!["manager"]!
        try check(fm["last_dismissal"]?["week"] == n(3) && fw["calendar"]?["week"] == n(9),"explicit dismissal week differs from unchanged calendar week")
        try check(fm["last_dismissal"]?["assessment"]?["decision"] == .string("Manager dismissed"),"dismissal captures assessment")
        try check(fm["employment_history"]?.array?.first?["to_season"] == .null && fm["employment_history"]?.array?.last?["departure"] == .string("sacked"),"last open matching employment closed")
        try check(fw["players"]!.array!.filter{$0["club_key"] == n(0)}.allSatisfy{$0["squad_status"] == nil},"all former-club squad statuses removed")
        try check(fe["wage_budget_minor_units"] == n(2200000) && fe["base_wage_budget_minor_units"] == n(2200000),"payroll from all twenty actual contracts")
        try check(fe["cash_minor_units"] == n(33000000) && fe["transfer_budget_minor_units"] == n(20000000),"healthy club cash and transfer budget")
        try check(fe["weekly_payroll_minor_units"] == n(123),"source leaves stored payroll stale deliberately")
        try check(fe["incoming_offers"] == enriched.state["economy"]?["incoming_offers"],"incoming offers preserved")
        try check(fe["embargo"] == .bool(false) && fe["pending_bids"]?.array == [] && fe["free_agent_negotiations"]?.array == [],"source reset fields")
        try check(fe["budget_review"]?["weekly_payroll_minor_units"] == n(2000000),"budget review actual payroll")
        try check(fe["ledger"]?.array?.count == 100 && fe["ledger"]?.array?.first?["old"] == n(6),"dismissal ledger cap100 not260")
        try check(fe["ledger"]?.array?.last?["tick"] == n(77) && fe["ledger"]?.array?.last?["amount_minor_units"] == n(33000001),"actual club ledger category amount tick")
        try check(fw["living"]?["ai_managers"]?.array?.count == beforeAI.count+1 && fw["living"]?["unemployed_managers"]?.array?.count == beforePool.count-1,"real replacement appended and pool consumed without replenish")
        let replacement=fw["living"]!["ai_managers"]!.array!.last!
        try check(beforePool.contains{$0["manager_id"] == replacement["manager_id"]},"replacement drawn from actual pool")
        try check(fw["living"]?["world_history"]?.array?.suffix(2).first?["event"] == .string("Dismissed after board performance review"),"explicit dismissal history retained alongside news history")
        try check(b(fired)["performance_review"] == nil && b(fired)["season_grace_through_match"] == nil,"dismissal clears only source review/grace fields")
        try check(fw["living"]?["job_search"]?["recovery_club_name"] == .null,"no fabricated recovery opening")
        let recoveryInput=try edit(enriched){w in
            var cs=w["clubs"]!.array!,c=cs[5].object!;c["division"] = .string("League Two");cs[5] = .object(c);w["clubs"] = .array(cs)
            var ds=w["divisions"]!.array!,d=ds[0].object!;d["clubs"] = .array((0..<5).map(n));ds[0] = .object(d);ds.append(.object(["name":.string("League Two"),"clubs":.array([n(5)])]));w["divisions"] = .array(ds)
            manager(&w){$0["reputation_scores"] = .object(["results":n(100),"transfers":n(100),"development":n(100),"infrastructure":n(100)])}
            living(&w){$0["vacancies"] = .array([.object(["club_key":n(5),"club_name":.string(names[5]),"manager_index":n(4),"status":.string("open"),"age":n(2)])])}
        }
        let actualRecovery=try run(recoveryInput,countries,week:3)
        try check(actualRecovery.world.state["living"]?["job_search"]?["recovery_club_name"] == .string(names[5]),"dismissal selects genuinely eligible recovery opening")
        try check(actualRecovery.world.state["living"]?["vacancies"]?.array?.first?["age"] == n(2),"human assessment does not progress AI vacancy age")
        try check(actualRecovery.world.state["living"]?["job_search"]?["approaches"]?.array == [],"no invented approach creation")
        let rich=try run(edit(enriched){w in economy(&w){$0["cash_minor_units"]=n(900000000)}} ,countries,week:3)
        try check(rich.world.state["economy"]?["ledger"]?.array?.last?["amount_minor_units"] == n(0),"zero injection still appends recap row")
        let minimum=try run(edit(enriched){w in w["players"] = .array(w["players"]!.array!.filter{$0["club_key"] != n(0)})},countries,week:3)
        try check(minimum.world.state["economy"]?["wage_budget_minor_units"] == n(500000),"minimum healthy wage budget")
        var headlines=Set<String>()
        for tick in 0..<4 {
            let output=try run(edit(enriched){w in calendar(&w){$0["tick"]=n(tick)};living(&w){$0["manager_news"] = .array(Array(repeating:.object(["old":n(1)]),count:22));$0["world_history"] = .array(Array(repeating:.object(["old":n(1)]),count:205))}},countries,week:3)
            let news=output.world.state["living"]!["manager_news"]!.array!;headlines.insert(news.last!["headline"]!.string!)
            try check(news.count == 20 && output.world.state["living"]?["world_history"]?.array?.count == 200,"news20/history200 retained")
            try check(news.last?["replacement_manager"] != nil && news.last?["board_quote"] != nil && news.last?["fan_quote"] != nil,"complete dismissal story")
        }
        try check(headlines.count == 4,"all four real story variants")
        for key in ["fixtures","players","clubs","divisions"]{try failure(.malformedWorld,edit(base){$0[key] = .null},countries)}
        try failure(.unsupportedShape,edit(base){$0["tables"] = .array(Array($0["tables"]!.array!.prefix(1)))},countries)
        try failure(.unsupportedShape,edit(base){w in manager(&w){$0["reputation_scores"] = n(1)}},countries)
        try failure(.arithmeticOverflow,edit(base){w in calendar(&w){$0["tick"] = .integer(Int64.max)}},countries)
        try check(ordinary.world.state["economy"] == base.state["economy"] && ordinary.world.state["players"] == base.state["players"],"no-dismissal finance/squad unchanged after normalization")
        // Actual full generated world is supported, not just a compact context.
        let full=try run(generated,countries)
        try check(full.world.state["clubs"]?.array?.count == 176 && full.world.state["tables"]?.array?.count == 80,"normal generated176-club80-table world supported")
        print("PASS \(checks) native human-board assessment unit checks; PHP parity PENDING explicit user approval")
    }
}
