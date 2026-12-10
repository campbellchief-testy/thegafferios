import Foundation

enum CompetitionDevelopmentTests {
    typealias V=PrimitiveValue
    static func run(_ t:BackendPrimitiveTestSupport)throws {
        let base=t.base,original=base
        try t.test("domestic raw order preserved and missing competitions append FA then League") {
            let existing=try LocalDomesticCupRuntime.refreshEntryRounds(state:LocalDomesticCupState(world:base,cupOrder:["League Cup","FA Cup"]))
            try t.check(existing.cupOrder==["League Cup","FA Cup"],"existing reverse order retained")
            let empty=try t.patch(base,["cups"],.object([:])),fresh=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:empty,cupOrder:[]))
            try t.check(fresh.cupOrder==["FA Cup","League Cup"],"actual append order")
            try t.check(fresh.world.state["cups"]?["FA Cup"]?["fixture_indexes"]?.array?.isEmpty==false,"real draw fixtures produced")
            try t.check(base==original && empty.state["cups"] == .object([:]),"scheduler caller immutable")
        }
        try t.test("domestic order admission and exact final watchability booleans") {
            try t.expect(LocalDomesticCupRuntime.Failure.self,"duplicate order",matches:{if case .invalidCupOrder=$0{return true};return false}){_=try LocalDomesticCupState(world:base,cupOrder:["FA Cup","FA Cup"])}
            let list=try t.patch(base,["cups"],.array([.object([:]),.object([:])]))
            try t.expect(LocalDomesticCupRuntime.Failure.self,"reversed cup list order",matches:{if case .invalidCupOrder=$0{return true};return false}){_=try LocalDomesticCupState(world:list,cupOrder:["1","0"])}
            let fa:V = .object(["competition":.string("FA Cup"),"round":.integer(7),"is_final":.bool(true)])
            try t.check(try LocalDomesticCupRuntime.isFinal(fixture:fa),"actual FA round7 final")
            try t.check(try LocalDomesticCupRuntime.isWatchableFinal(fixture:fa),"FA watchable final")
            try t.check(!(try LocalDomesticCupRuntime.isFinal(fixture:.object(["competition":.string("FA Cup"),"round":.integer(7),"is_final":.integer(1)]))),"numeric flag not boolean final")
            try t.check(!(try LocalDomesticCupRuntime.isWatchableFinal(fixture:.object(["competition":.string("UEFA Cup"),"is_final":.bool(true)]))),"UEFA final not watchable")
        }
        try t.test("domestic actual semifinal winners append final then record supplied final winner") {
            // Explicit derived completed semifinals and later completed final INPUTS, not simulated reports.
            let semifinals:[V] = (0..<2).map { i in
                let home:Int64 = Int64(i*2)
                let away:Int64 = Int64(i*2+1)
                let row:[String:V] = ["competition":.string("FA Cup"),"round":.integer(6),"date":.string("2027-02-10"),"home_club_key":.integer(home),"away_club_key":.integer(away),"home_goals":.integer(1),"away_goals":.integer(0),"winner_club_key":.integer(home),"knockout":.bool(true),"is_final":.bool(false)]
                return .object(row)
            }
            let w=try t.edit(base){w in
                w["fixtures"] = .array(semifinals)
                var cups=w["cups"]!.object!,fa=cups["FA Cup"]!.object!,league=cups["League Cup"]!.object!
                fa["winner"] = .null;fa["current_round"] = .integer(6);fa["fixture_indexes"] = .array([.integer(0),.integer(1)]);fa["byes"] = .array([]);fa["rounds"] = .object([:]);cups["FA Cup"] = .object(fa)
                league["fixture_indexes"] = .array([]);cups["League Cup"] = .object(league);w["cups"] = .object(cups)
            }
            let advanced=try LocalDomesticCupRuntime.advanceCompletedRounds(state:LocalDomesticCupState(world:w,cupOrder:["FA Cup","League Cup"])),fixtures=advanced.world.state["fixtures"]!.array!
            try t.check(fixtures.count==3 && fixtures[2]["round"] == .integer(7) && fixtures[2]["date"] == .string("2027-03-06"),"one actual final appended at source date")
            try t.check(fixtures[2]["home_club_key"] == .integer(0) && fixtures[2]["away_club_key"] == .integer(2) && fixtures[2]["home_goals"] == .null,"actual winner order, final initially unplayed")
            var completed=try t.patch(advanced.world,["fixtures","2","home_goals"],.integer(0));completed=try t.patch(completed,["fixtures","2","away_goals"],.integer(1));completed=try t.patch(completed,["fixtures","2","winner_club_key"],.integer(2))
            let final=try LocalDomesticCupRuntime.advanceCompletedRounds(state:LocalDomesticCupState(world:completed,cupOrder:advanced.cupOrder))
            try t.check(final.world.state["cups"]?["FA Cup"]?["winner"] == .integer(2) && final.world.state["cups"]?["FA Cup"]?["fixture_indexes"] == .array([]),"source final winner recorded")
            try t.check(final.world.state["fixtures"]?.array?.count==3,"no second final appended")
        }
        try t.test("European qualification allocates unique fields and explicit existing order survives") {
            let fields=try LocalEuropeanCompetitionRuntime.qualificationFields(world:base),all=fields.values.flatMap{$0}
            try t.check(Set(fields.keys)==["European Cup","Cup Winners' Cup","UEFA Cup"] && fields.values.allSatisfy{$0.count==32},"three32-club qualification fields")
            try t.check(Set(all).count==96,"no club appears twice across competitions")
            let order=["UEFA Cup","European Cup","Cup Winners' Cup"],initialized=try LocalEuropeanCompetitionRuntime.initialize(state:LocalEuropeanCompetitionState(world:base,competitionOrder:order))
            try t.check(initialized.competitionOrder==order,"existing raw Europe order retained")
            let prepared=try LocalEuropeanCompetitionRuntime.prepareNextSeason(state:initialized)
            try t.check(prepared.world.state["next_european_entrants"]?.object?.count==3,"actual next-season fields prepared")
            try t.check(prepared.world.state["calendar"]==initialized.world.state["calendar"],"qualification does not advance season")
        }
        try t.test("European source-only tie aggregates away goals and checked overflow") {
            let home=try LocalEuropeanCompetitionRuntime.tieState(firstLeg:LocalTwoLegContext(firstLegHome:1,firstLegAway:2),secondLegHome:0,secondLegAway:1)
            try t.check(home.aggregateHome==2 && home.aggregateAway==2 && home.awayGoalsHome==2 && home.awayGoalsAway==1 && !home.needsDecider,"home-side away-goal advantage")
            let away=try LocalEuropeanCompetitionRuntime.tieState(firstLeg:LocalTwoLegContext(firstLegHome:1,firstLegAway:0),secondLegHome:2,secondLegAway:1)
            try t.check(away.aggregateHome==2 && away.aggregateAway==2 && away.awayGoalsAway>away.awayGoalsHome && !away.needsDecider,"away-side away-goal advantage")
            let level=try LocalEuropeanCompetitionRuntime.tieState(firstLeg:LocalTwoLegContext(firstLegHome:1,firstLegAway:2),secondLegHome:1,secondLegAway:2)
            try t.check(level.levelOnAggregate && level.levelOnAwayGoals && level.needsDecider,"true decider condition")
            try t.expect(LocalEuropeanCompetitionRuntime.Failure.self,"tie overflow",matches:{if case .malformedWorld=$0{return true};return false}){_=try LocalEuropeanCompetitionRuntime.tieState(firstLeg:LocalTwoLegContext(firstLegHome:0,firstLegAway:Int.max),secondLegHome:1,secondLegAway:0)}
        }
        try t.test("deciding leg context reads only actual played first leg and rejects order mismatch") {
            let first:V = .object(["leg":.integer(1),"european_tie_key":.string("A"),"home_goals":.integer(1),"away_goals":.integer(2)]),second:V = .object(["leg":.integer(2),"european_tie_key":.string("A")])
            let w=try LocalWorldState(state:.object(["fixtures":.array([first])]))
            try t.check(try LocalEuropeanCompetitionRuntime.decidingLegContext(world:w,fixture:second)==LocalTwoLegContext(firstLegHome:1,firstLegAway:2),"actual first-leg orientation")
            let unplayed=try t.patch(w,["fixtures","0","home_goals"],.null)
            try t.check(try LocalEuropeanCompetitionRuntime.decidingLegContext(world:unplayed,fixture:second)==nil,"unplayed first leg no context")
            try t.expect(LocalEuropeanCompetitionRuntime.Failure.self,"Europe duplicate order",matches:{if case .invalidCompetitionOrder=$0{return true};return false}){_=try LocalEuropeanCompetitionState(world:base,competitionOrder:["European Cup","European Cup"])}
        }
        var plansWorld=try t.normal()
        plansWorld=try t.patch(plansWorld,["players","0","age"],.integer(20))
        plansWorld=try t.patch(plansWorld,["players","1","age"],.integer(20));plansWorld=try t.patch(plansWorld,["players","1","position"],.string("Centre midfield"))
        plansWorld=try t.patch(plansWorld,["players","2","age"],.integer(20));plansWorld=try t.patch(plansWorld,["players","2","position"],.string("Right midfield"))
        plansWorld=try t.patch(plansWorld,["living","development_plans"],.object([:]))
        let empty=try LocalPlayerDevelopmentPlanState(world:plansWorld,planOrder:[])
        let one=try LocalPlayerDevelopmentPlans.set(state:empty,playerKey:1,role:"Centre midfield",minutesGoal:900),two=try LocalPlayerDevelopmentPlans.set(state:one,playerKey:2,role:"Right midfield",minutesGoal:900)
        try t.test("development set order eligibility and minimum target have exact boundaries") {
            try t.check(two.planOrder==["0-1","0-2"],"insertion order explicit")
            try t.expect(LocalPlayerDevelopmentPlans.Failure.self,"goal89",matches:{if case .invalidGoalOrRole=$0{return true};return false}){_=try LocalPlayerDevelopmentPlans.set(state:empty,playerKey:1,role:"Centre midfield",minutesGoal:89)}
            try t.expect(LocalPlayerDevelopmentPlans.Failure.self,"goal6001",matches:{if case .invalidGoalOrRole=$0{return true};return false}){_=try LocalPlayerDevelopmentPlans.set(state:empty,playerKey:1,role:"Centre midfield",minutesGoal:6001)}
            let old=try t.patch(plansWorld,["players","1","age"],.integer(24))
            try t.expect(LocalPlayerDevelopmentPlans.Failure.self,"age24",matches:{if case .ineligiblePlayer=$0{return true};return false}){_=try LocalPlayerDevelopmentPlans.set(state:LocalPlayerDevelopmentPlanState(world:old,planOrder:[]),playerKey:1,role:"Centre midfield",minutesGoal:900)}
            try t.check(empty.world==plansWorld,"set caller remains plan-free")
        }
        let report:V = .object(["ratings":.array([.object(["player_key":.integer(1)]),.object(["player_key":.integer(2)])]),"substitutions":.array([.object(["player_key":.integer(2),"replaced_player_key":.integer(1),"minute":.integer(60)])])])
        try t.test("development substitute60 and30 minutes deduplicate then review after four") {
            let first=try LocalPlayerDevelopmentPlans.recordMatch(state:two,result:report,fixtureIndex:0)
            try t.check(first.world.state["living"]?["development_plans"]?["0-1"]?["minutes"] == .integer(60) && first.world.state["living"]?["development_plans"]?["0-2"]?["minutes"] == .integer(30),"concrete played-minute split")
            try t.check(try LocalPlayerDevelopmentPlans.recordMatch(state:first,result:report,fixtureIndex:0)==first,"same fixture not counted twice")
            var fourth=first;for index in [1,2,3]{fourth=try LocalPlayerDevelopmentPlans.recordMatch(state:fourth,result:report,fixtureIndex:index)}
            let view=try LocalPlayerDevelopmentPlans.view(state:fourth)
            try t.check(fourth.world.state["living"]?["development_plans"]?["0-1"]?["minutes"] == .integer(240),"four concrete60-minute appearances")
            try t.check(view["plans"]!.array![0]["target_met"] == .bool(false),"240 minutes does not meet900 target")
            try t.check(view["plans"]!.array![0]["feedback"]!.string!.contains("After 4 competitive club matches: 240 minutes"),"actual fourth-review text")
        }
        try t.test("development red card and extra time bound entries to37 and15 minutes") {
            let result:V = .object(["extra_time":.bool(true),"ratings":report["ratings"]!,"substitutions":.array([.object(["player_key":.integer(2),"replaced_player_key":.integer(3),"minute":.integer(105)])]),"cards":.array([.object(["player_key":.integer(1),"minute":.integer(37),"outcome":.string("red-card")])])])
            let updated=try LocalPlayerDevelopmentPlans.recordMatch(state:two,result:result,fixtureIndex:7)
            try t.check(updated.world.state["living"]?["development_plans"]?["0-1"]?["minutes"] == .integer(37) && updated.world.state["living"]?["development_plans"]?["0-2"]?["minutes"] == .integer(15),"red and extra-time concrete minutes")
        }
        try t.test("development live correction is idempotent and friendly correction is no-op") {
            let played=try LocalPlayerDevelopmentPlans.recordMatch(state:two,result:.object(["ratings":report["ratings"]!]),fixtureIndex:0)
            let corrected=try LocalPlayerDevelopmentPlans.recordSubstitution(state:played,fixtureIndex:0,season:1,minute:60,duration:90,outgoing:1,incoming:2)
            try t.check(corrected.world.state["living"]?["development_plans"]?["0-1"]?["minutes"] == .integer(60) && corrected.world.state["living"]?["development_plans"]?["0-2"]?["minutes"] == .integer(30),"live saved minutes corrected")
            try t.check(try LocalPlayerDevelopmentPlans.recordSubstitution(state:corrected,fixtureIndex:0,season:1,minute:60,duration:90,outgoing:1,incoming:2)==corrected,"same live correction not doubled")
            try t.check(try LocalPlayerDevelopmentPlans.recordSubstitution(state:played,fixtureIndex:-4,season:1,minute:60,duration:90,outgoing:1,incoming:2)==played,"source friendly correction no-op")
        }
        try t.test("development rating false null and missing do not accidentally select player0") {
            let zero=try LocalPlayerDevelopmentPlans.set(state:empty,playerKey:0,role:"Goalkeeper",minutesGoal:90)
            for (rating,minutes) in [(V.object(["player_key":.bool(false)]),0),(.object(["player_key":.null]),0),(.object([:]),0),(.object(["player_key":.integer(0)]),90)] {
                let actual=try LocalPlayerDevelopmentPlans.recordMatch(state:zero,result:.object(["ratings":.array([rating])]),fixtureIndex:1)
                try t.check(actual.world.state["living"]?["development_plans"]?["0-0"]?["minutes"] == .integer(Int64(minutes)),"literal participant coercion control")
            }
            let boolean=try LocalPlayerDevelopmentPlans.recordMatch(state:one,result:.object(["ratings":.array([.object(["player_key":.bool(true)])])]),fixtureIndex:2)
            try t.check(boolean.world.state["living"]?["development_plans"]?["0-1"]?["minutes"] == .integer(90),"true identifies integer1")
        }
        try t.test("development malformed empty report and array order reject exact adapter cases") {
            try t.expect(LocalPlayerDevelopmentPlans.Failure.self,"empty plans malformed ratings",matches:{if case .malformedWorld=$0{return true};return false}){_=try LocalPlayerDevelopmentPlans.recordMatch(state:empty,result:.object([:]),fixtureIndex:0)}
            try t.check(try LocalPlayerDevelopmentPlans.recordMatch(state:empty,result:.object(["ratings":.array([])]),fixtureIndex:0)==empty,"valid empty plans unchanged")
            let list=try t.patch(plansWorld,["living","development_plans"],.array([.object([:]),.object([:])]))
            try t.expect(LocalPlayerDevelopmentPlans.Failure.self,"reversed list order",matches:{if case .invalidPlanOrder=$0{return true};return false}){_=try LocalPlayerDevelopmentPlanState(world:list,planOrder:["1","0"])}
        }
        try t.test("development retention drops oldest historical plan and appends current plan") {
            let sample=one.world.state["living"]!["development_plans"]!["0-1"]!.object!,order=(2000..<2100).map{"0-\($0)"}
            var historical:[String:V]=[:]
            for (offset,key) in order.enumerated(){var row=sample;row["player_key"] = .integer(Int64(2000+offset));historical[key] = .object(row)}
            let w=try t.patch(plansWorld,["living","development_plans"],.object(historical)),state=try LocalPlayerDevelopmentPlanState(world:w,planOrder:order)
            let updated=try LocalPlayerDevelopmentPlans.set(state:state,playerKey:1,role:"Centre midfield",minutesGoal:900)
            try t.check(updated.planOrder.count==100 && updated.planOrder.first=="0-2001" && updated.planOrder.last=="0-1","newest100 explicit history order")
            try t.check(updated.world.state["living"]?["development_plans"]?["0-2000"]==nil,"oldest dropped")
            try t.check(state.planOrder==order,"caller history retained")
        }
    }
}
