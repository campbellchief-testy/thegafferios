import Foundation

enum CompetitiveManagedIntervalTests {
    typealias V=DomainValue
    typealias F=SeasonFlowFixtures056
    static func managed(_ t:BackendDomainTestSupport)throws {
        let prepared=try F.derivedClosed(t,pendingLeague:true,catchup:true)
        var input=prepared.world;let selection=try t.selection(&input),original=input,cpu=prepared.cpuIndex!
        try t.check(input.state["fixtures"]!.array![prepared.leagueIndex]["home_goals"] == .null && input.state["fixtures"]!.array![cpu]["home_goals"] == .null,"managed and CPU controls genuinely unplayed")
        var career=LocalLivingCareer(world:input,catalogue:t.catalogue);try career.ensure();input=try career.snapshot()
        try t.check(input.state["living"]?["manager"]?["status"] == .string("employed") && input.state["living"]?["board"]?["appointment_matches_played"] == .integer(0),"real ensure retained late-appointment eligibility")
        let human=Int(input.state["human_club_key"]!.integer!),playedBefore=t.player(input,selection.starting[0])
        print("INPUT actual competitive spatial computation and earlier CPU catchup")
        let full=try LocalManagedMatchComputation.play(state:F.ordered(input),cupOrder:F.cups,planOrder:[],fixtureIndex:prepared.leagueIndex,selection:selection,mode:.full,catalogue:t.catalogue)
        try t.test("032033 real competitive computation catches up CPU and preserves explicit order") {
            try t.check(full.report["competition"] == .string("Premier League") && full.report["neutral_final"] == .bool(false),"actual managed competitive branch")
            try t.check(full.state.world.state["fixtures"]!.array![prepared.leagueIndex]["home_goals"]?.integer != nil && full.state.world.state["fixtures"]!.array![cpu]["home_goals"]?.integer != nil,"both actual kernels scored their controls")
            let table=full.state.world.state["tables"]?.array?[human] ?? full.state.world.state["tables"]?[String(human)]
            try t.check(table?["played"] == .integer(30),"actual final league appearance recorded")
            try t.check(full.cupOrder==F.cups && full.state.competitionOrder==F.europe,"reverse cup/Europe order through CPU and scheduler mutations")
            try t.check(full.report["board_review"] != nil && full.report["season_advanced"] == .bool(false),"human assessment surface and no final-season shortcut")
            try t.check(full.compact["ratings"]?.array?.contains{$0["player_key"]?.integer != nil}==true && full.report["ratings"]?.array?.allSatisfy{$0["player_key"]==nil}==true,"private and public player identity boundaries")
            try t.check(t.player(input,selection.starting[0])==playedBefore && original.state["fixtures"]!.array![cpu]["home_goals"] == .null,"caller state remains unpublished")
        }
        try t.test("032 playback projection cannot change computed competitive world or score") {
            let instant=try LocalManagedMatchComputation.play(state:F.ordered(input),cupOrder:F.cups,planOrder:[],fixtureIndex:prepared.leagueIndex,selection:selection,mode:.instant,catalogue:t.catalogue)
            try t.check(instant.state.world==full.state.world && instant.compact==full.compact,"mode does not change world/private result")
            try t.check(instant.matchSeed==full.matchSeed && instant.report["home_goals"]==full.report["home_goals"] && instant.report["away_goals"]==full.report["away_goals"],"same actual seed and score")
            try t.check(instant.report["playback_mode"] == .string("instant") && full.report["playback_mode"] == .string("full"),"honest public mode labels")
        }
    }
    static func finals(_ t:BackendDomainTestSupport)throws {
        let neutral=try F.finalInput(t,competition:"FA Cup",home:1,away:2)
        var input=neutral.world;let selection=try t.selection(&input),before=input
        let finalFixture=input.state["fixtures"]!.array![neutral.index]
        try t.check(finalFixture["home_goals"] == .null && finalFixture["home_club_key"] != input.state["human_club_key"] && finalFixture["away_club_key"] != input.state["human_club_key"],"genuine unplayed neutral fixture input")
        try t.check(try LocalDomesticCupRuntime.isWatchableFinal(fixture:finalFixture),"actual accepted watchable predicate")
        let watched=try LocalManagedMatchComputation.play(state:F.ordered(input),cupOrder:F.cups,planOrder:[],fixtureIndex:neutral.index,selection:selection,mode:.criticalOnly,catalogue:t.catalogue)
        try t.test("032 real neutral FA final uses AI selections without human match or weekly advance") {
            try t.check(watched.report["neutral_final"] == .bool(true) && watched.report["cup_final"] == .bool(true),"watchable neutral final branch")
            try t.check(watched.report["board_review"] == .null && watched.state.world.state["managed_matches_played"]==before.state["managed_matches_played"],"not a managed-club appearance")
            try t.check(watched.state.world.state["cups"]?["FA Cup"]?["winner"]?.integer != nil && watched.report["cup_winner"]?.string != nil,"real played final winner and presentation")
            try t.check(watched.report["season_advanced"] == .bool(false) && watched.state.world.state["economy"]?["market_tick"] == .integer(7),"FA final not annual route or weekly settlement")
            try t.check(input==before,"neutral caller immutable")
        }
        let european=try F.finalInput(t,competition:"European Cup",home:0,away:64)
        var end=european.world;let endSelection=try t.selection(&end),original=end
        try t.check(end.state["calendar"]?["stage"] != .string("season-complete-v2") && end.state["european_competitions"]?["European Cup"]?["winner"] == .null,"final route cannot be a completed no-op")
        try t.check(end.state["fixtures"]!.array!.filter{$0["home_goals"] == .null}.count==1,"sole remaining actual European final")
        print("INPUT real managed European final → one weekly → completion → annual → rollover")
        let result=try LocalManagedMatchComputation.play(state:F.ordered(end),cupOrder:F.cups,planOrder:[],fixtureIndex:european.index,selection:endSelection,mode:.instant,catalogue:t.catalogue)
        try t.test("032 European final performs one finance and keeps retained result after rollover reset") {
            try t.check(result.report["season_advanced"] == .bool(true) && result.report["season_completed"] == .bool(true),"actual final-season branch")
            try t.check(result.metadata.season==2 && result.metadata.gameWeek==1 && result.state.world.state["calendar"]?["stage"] == .string("preseason-weeks"),"actual annual/rollover output")
            try t.check(result.state.world.state["economy"]?["market_tick"] == .integer(8),"exactly one final weekly tick from explicit7")
            let ledger=result.state.world.state["economy"]!["ledger"]!.array!
            try t.check(ledger.filter{$0["tick"] == .integer(8) && $0["category"] == .string("wages")}.count==1,"no second weekly wage posting")
            try t.check(result.report["season_finance"]?.object != nil && result.report["season_review"]?.object != nil,"actual finance and annual review returned")
            try t.check(result.state.world.state["match_reports"] == .array([]) && result.state.world.state["calendar"]?["friendly_match_reports"] == .array([]),"fresh world report collections reset")
            try t.check(result.compact["fixture_index"] == .integer(Int64(european.index)) && result.compact["home_goals"]==result.report["home_goals"] && result.compact["away_goals"]==result.report["away_goals"],"retained original final result independent of cleared world")
            try t.check(result.report["ratings"]?.array?.allSatisfy{$0["player_key"]==nil}==true && result.compact["ratings"]?.array?.contains{$0["player_key"] != nil}==true,"final privacy and private identities retained")
            try t.check(result.cupOrder==F.cups && result.state.competitionOrder==["European Cup","Cup Winners' Cup","UEFA Cup"],"source order after real remove/reinitialize")
            try t.check(end==original,"entire final route caller immutable")
        }
    }
    static func interval(_ t:BackendDomainTestSupport)throws {
        var world=try F.normalized(t.base,t);let selection=try t.selection(&world)
        print("INPUT real native friendly and actual settled interval for decision projections")
        let match=try LocalManagedMatchComputation.play(state:t.europe(world),cupOrder:t.cups(world),planOrder:[],fixtureIndex:-4,selection:selection,mode:.instant,catalogue:t.catalogue)
        let weekly=try LocalWeeklyIntervalComputation.settle(current:match.state.world,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")
        let players=weekly.world.state["players"]!.array!,index=players.firstIndex{$0["club_key"]==weekly.world.state["human_club_key"] && ($0["age"]?.integer ?? 0)>=18}!,key=Int(players[index]["player_key"]!.integer!)
        var pending=try t.patch(weekly.world,["players",String(index),"contract","expires_tick"],weekly.world.state["calendar"]!["contract_tick"]!)
        pending=try t.patch(pending,["players",String(index),"contract","renewal_attempts"],.integer(0));pending=try t.patch(pending,["players",String(index),"contract","renewal_status"],.string("pending"));pending=try t.patch(pending,["economy","cash_minor_units"],.integer(20_000_000_000));pending=try t.patch(pending,["economy","transfer_budget_minor_units"],.integer(20_000_000_000))
        let quote=try LocalContractDecisions.quote(world:pending,playerKey:key),wage=Int(quote["minimum_weekly_wage_minor_units"]!.integer!)*2,fee=Int(quote["minimum_signing_fee_minor_units"]!.integer!)
        try t.check(quote["expired"] == .bool(true) && fee>0,"actual expired quote and nonzero fee input")
        let original=pending
        try t.test("035 accepted explicit renewal projects real fee terms ledger and immutable input") {
            let result=try LocalClubDecisionComputation.apply(state:t.economy(pending),settledIntervalWorld:pending,decision:.renew(playerKey:key,weeklyWage:wage,years:2,signingFee:fee),catalogue:t.catalogue)
            try t.check(result.effect["contract_outcome"]?["status"] == .string("agreed") && result.effect["contract"]?["weekly_wage_minor_units"] == .integer(Int64(wage)),"actual agreed explicit terms")
            try t.check(result.effect["contract"]?["expires_tick"] == .integer(pending.state["calendar"]!["contract_tick"]!.integer!+104),"two52-game years")
            try t.check(result.effect["cash_after_minor_units"] == .integer(20_000_000_000-Int64(fee)),"only explicit fee debited")
            try t.check(result.effect["ledger_entries"]?.array?.contains{$0["category"] == .string("signing-on-fee") && $0["amount_minor_units"] == .integer(-Int64(fee))}==true,"actual fee ledger effect")
            try t.check(result.state.world.state["calendar"]==pending.state["calendar"] && result.state.world.state["economy"]?["market_tick"]==pending.state["economy"]?["market_tick"],"decision does not settle another week")
            try t.check(pending==original,"successful renewal caller immutable")
        }
        try t.test("035 valid low offer records rejection rather than charge or exception") {
            let result=try LocalClubDecisionComputation.apply(state:t.economy(pending),settledIntervalWorld:pending,decision:.renew(playerKey:key,weeklyWage:1,years:2,signingFee:0),catalogue:t.catalogue)
            try t.check(result.effect["contract_outcome"]?["status"] == .string("rejected") && result.effect["contract_outcome"]?["attempts"] == .integer(1),"actual negotiation rejection")
            try t.check(result.effect["cash_before_minor_units"]==result.effect["cash_after_minor_units"] && result.effect["ledger_entries"] == .array([]),"rejected offer is fee neutral")
            try t.check(result.effect["contract"]?["weekly_wage_minor_units"]==t.player(pending,key)?["contract"]?["weekly_wage_minor_units"],"existing wage remains")
        }
        let added=try LocalLivingCommands.apply(state:t.living(weekly.world),command:.addTrialist(position:"Centre back",trialMatches:2),catalogue:t.catalogue),trials=added.state.world.state["living"]!["youth"]!["trialists"]!.array!,trialIndex=trials.count-1,trialKey=trials[trialIndex]["trialist_key"]!.string!
        var review=try t.patch(added.state.world,["living","youth","trialists",String(trialIndex),"review_pending"],.bool(true));review=try t.patch(review,["living","youth","trialists",String(trialIndex),"trial_matches_remaining"],.integer(1));review=try t.patch(review,["living","youth","trialists",String(trialIndex),"trial_matches_completed"],.integer(1))
        try t.check(review.state["living"]?["manager"]?["status"] == .string("employed") && trials[trialIndex]["age"]!.integer!<18,"real generated youth profile and employed interval")
        try t.check(review.state["players"]!.array!.filter{$0["club_key"]==review.state["human_club_key"] && ($0["age"]?.integer ?? 99)<18}.count<10,"actual signing capacity precondition")
        try t.test("035 sign retain release project distinct actual academy effects") {
            let signed=try LocalClubDecisionComputation.apply(state:t.economy(review),settledIntervalWorld:review,decision:.signTrialist(key:trialKey),catalogue:t.catalogue)
            try t.check(signed.effect["academy_outcome"] == .string("signed") && signed.effect["trialist_present"] == .bool(false) && signed.effect["new_player_key"]?.integer != nil,"actual signed outcome")
            let newborn=t.player(signed.state.world,Int(signed.effect["new_player_key"]!.integer!))!
            try t.check(newborn["contract"]?["youth_contract"] == .bool(true) && newborn["contract"]?["weekly_wage_minor_units"] == .integer(25000),"registered youth terms")
            let retained=try LocalClubDecisionComputation.apply(state:t.economy(review),settledIntervalWorld:review,decision:.retainTrialist(key:trialKey),catalogue:t.catalogue)
            try t.check(retained.effect["academy_outcome"] == .string("retained") && retained.effect["trialist"]?["review_pending"] == .bool(false) && retained.effect["trialist"]?["trial_matches_remaining"] == .integer(1),"review retained without extra match")
            let released=try LocalClubDecisionComputation.apply(state:t.economy(review),settledIntervalWorld:review,decision:.releaseTrialist(key:trialKey),catalogue:t.catalogue)
            try t.check(released.effect["academy_outcome"] == .string("released") && released.effect["new_player_key"] == .null,"release does not register youth")
            try t.check(review.state["living"]!["youth"]!["trialists"]!.array![trialIndex]["review_pending"] == .bool(true),"all three choices leave common caller unchanged")
        }
        try t.test("035 strict clock market and numeric mismatches cannot be normalized away") {
            let stale=try t.patch(match.state.world,["calendar","contract_tick"],.integer(match.state.world.state["calendar"]!["contract_tick"]!.integer!+1))
            try t.expect(LocalIntervalComputationFailure.notCurrent("Accounts for this original match are no longer an unsettled current interval."),"clock mismatch"){_=try LocalWeeklyIntervalComputation.settle(current:stale,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")}
            let wrongMarket=try t.patch(pending,["economy","market_tick"],.integer(pending.state["economy"]!["market_tick"]!.integer!+1))
            try t.expect(LocalIntervalComputationFailure.notCurrent("This decision no longer belongs to the settled first-friendly interval."),"decision market mismatch"){_=try LocalClubDecisionComputation.apply(state:t.economy(wrongMarket),settledIntervalWorld:pending,decision:.releaseExpired(playerKey:key),catalogue:t.catalogue)}
            let decimal=try t.patch(weekly.world,["economy","market_tick"],.number(1.0))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Invalid accounts integer."),"decimal clock"){_=try LocalWeeklyIntervalComputation.projectLedger(world:decimal,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")}
        }
        try t.test("035 actual ledger corrupt chain extra key and cash fail exact evidence checks") {
            let tick=weekly.world.state["economy"]!["market_tick"]!,ledger=weekly.world.state["economy"]!["ledger"]!.array!,indexes=ledger.indices.filter{ledger[$0]["tick"]==tick}
            try t.check(indexes.count>=2,"nonvacuous actual weekly chain has two rows")
            let second=indexes[1],balance=ledger[second]["balance_minor_units"]!.integer!
            let broken=try t.patch(weekly.world,["economy","ledger",String(second),"balance_minor_units"],.integer(balance+1))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Broken accounts balance chain."),"broken chain"){_=try LocalWeeklyIntervalComputation.projectLedger(world:broken,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")}
            let extra=try t.patch(weekly.world,["economy","ledger",String(indexes[0]),"unexpected"],.bool(true))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Invalid accounts ledger row."),"extra field"){_=try LocalWeeklyIntervalComputation.projectLedger(world:extra,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")}
            let wrongCash=try t.patch(weekly.world,["economy","cash_minor_units"],.integer(weekly.world.state["economy"]!["cash_minor_units"]!.integer!+1))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Accounts cash does not match ledger."),"cash mismatch"){_=try LocalWeeklyIntervalComputation.projectLedger(world:wrongCash,originalMatchWorld:match.state.world,sourceMatchOperationID:"native056-source")}
        }
    }
}
