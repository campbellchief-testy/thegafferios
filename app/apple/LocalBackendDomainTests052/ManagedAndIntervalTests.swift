import Foundation

enum ManagedAndIntervalTests {
    typealias V=DomainValue
    static func run(_ t:BackendDomainTestSupport)throws {
        var input=try t.normal();let selection=try t.selection(&input),original=input
        try t.test("032 admission rejects missing fixture duplicate cup order and foreign interactive match") {
            try t.expect(LocalManagedMatchComputation.Failure.missingFixture,"missing friendly"){_=try LocalManagedMatchComputation.play(state:t.europe(input),cupOrder:t.cups(input),planOrder:[],fixtureIndex:-5,selection:selection,mode:.instant,catalogue:t.catalogue)}
            try t.expect(LocalManagedMatchComputation.Failure.invalidCupOrder,"duplicate managed cup order"){_=try LocalManagedMatchComputation.play(state:t.europe(input),cupOrder:["FA Cup","FA Cup"],planOrder:[],fixtureIndex:-4,selection:selection,mode:.instant,catalogue:t.catalogue)}
            let human=input.state["human_club_key"]!,index=input.state["fixtures"]!.array!.firstIndex{$0["home_club_key"] != human && $0["away_club_key"] != human}!
            try t.expect(LocalManagedMatchComputation.Failure.interactiveFixtureRequired,"foreign league match"){_=try LocalManagedMatchComputation.play(state:t.europe(input),cupOrder:t.cups(input),planOrder:[],fixtureIndex:index,selection:selection,mode:.instant,catalogue:t.catalogue)}
            try t.check(input==original,"admission caller unchanged")
        }
        // One REAL future native simulation. No supplied/canned report, expected score, PHP output or socket.
        print("INPUT real native friendly computation; score is not specified by the test")
        let match=try LocalManagedMatchComputation.play(state:t.europe(input),cupOrder:t.cups(input),planOrder:[],fixtureIndex:-4,selection:selection,mode:.instant,catalogue:t.catalogue)
        try t.test("032 actual friendly keeps public private and world report identities aligned") {
            try t.check(match.report["fixture_index"] == .integer(-4) && match.compact["fixture_index"] == .integer(-4),"same friendly identity")
            try t.check(match.fixture["home_club_key"]==input.state["human_club_key"],"first friendly human home")
            try t.check(match.report["fixture_date"] == .string("2026-07-11"),"actual Gregorian preseason date")
            try t.check(match.report["home_goals"]?.integer != nil && match.report["away_goals"]?.integer != nil,"actual engine scores present")
            try t.check(match.report["home_goals"]==match.compact["home_goals"] && match.report["away_goals"]==match.compact["away_goals"],"public and retained scores agree")
            try t.check(match.report["season_advanced"] == .bool(false),"friendly not final-season route")
            try t.check(match.state.world.state["fixtures"]==input.state["fixtures"],"friendly does not score league fixtures")
            try t.check(match.state.world.state["calendar"]?["tick"] == .integer(1),"one managed tick")
            try t.check(match.state.world.state["calendar"]?["season"] == .integer(1),"no rollover")
            try t.check(match.state.world.state["economy"]?["market_tick"]==input.state["economy"]?["market_tick"],"weekly settlement remains separate")
            try t.check(match.report["ratings"]?.array?.allSatisfy{$0["player_key"]==nil}==true,"public ratings omit private player keys")
            try t.check(match.compact["ratings"]?.array?.contains{$0["player_key"]?.integer != nil}==true,"retained ratings keep actual identities")
            try t.check(input==original,"real simulation does not mutate caller")
        }
        try t.test("032 already scored friendly cannot be computed twice") {
            try t.expect(LocalManagedMatchComputation.Failure.completedFixture,"completed friendly"){_=try LocalManagedMatchComputation.play(state:match.state,cupOrder:match.cupOrder,planOrder:match.planOrder,fixtureIndex:-4,selection:selection,mode:.instant,catalogue:t.catalogue)}
        }
        var settledForDecisions:LocalWorldState?
        try t.test("035 actual weekly interval is separate and settles exactly one market tick") {
            let before=match.state.world,result=try LocalWeeklyIntervalComputation.settle(current:before,originalMatchWorld:before,sourceMatchOperationID:"native-unit-match")
            settledForDecisions=result.world
            try t.check(result.world.state["economy"]?["market_tick"] == .integer(1),"one weekly market advance")
            try t.check(result.world.state["calendar"]==before.state["calendar"],"settlement keeps match/contract interval clocks")
            try t.check(result.ledgerEffect["source_match_operation_id"] == .string("native-unit-match"),"computational source echo, not ownership proof")
            try t.check(result.ledgerEffect["opening_balance_minor_units"]==result.finance["opening_balance"],"opening finance agrees")
            try t.check(result.ledgerEffect["closing_balance_minor_units"]==result.world.state["economy"]?["cash_minor_units"],"ledger cash agrees")
            try t.check(result.ledgerEffect["entries"]?.array?.isEmpty==false,"actual weekly ledger not empty")
            try t.expect(LocalIntervalComputationFailure.notCurrent("Accounts for this original match are no longer an unsettled current interval."),"same match not settled again"){_=try LocalWeeklyIntervalComputation.settle(current:result.world,originalMatchWorld:before,sourceMatchOperationID:"native-unit-match")}
            try t.check(before==match.state.world,"weekly caller immutable")
        }
        try t.test("035 actual settled expired-senior release projects its real effect") {
            let settled=settledForDecisions!,players=settled.state["players"]!.array!,row=players.firstIndex{$0["club_key"]==settled.state["human_club_key"] && ($0["age"]?.integer ?? 0)>=18}!,key=Int(players[row]["player_key"]!.integer!)
            let pending=try t.patch(settled,["players",String(row),"contract","expires_tick"],settled.state["calendar"]!["contract_tick"]!)
            let result=try LocalClubDecisionComputation.apply(state:t.economy(pending),settledIntervalWorld:pending,decision:.releaseExpired(playerKey:key),catalogue:t.catalogue)
            try t.check(result.effect["action"] == .string("release-expired-player") && result.effect["player_present"] == .bool(false),"real release projected")
            try t.check(result.effect["cash_before_minor_units"]==result.effect["cash_after_minor_units"],"release without compensation")
            try t.check(t.player(result.state.world,key)==nil && t.player(pending,key) != nil,"success publishes only returned value")
        }
        try t.test("035 concrete ledger chain and corrupted row have independent expectations") {
            var opening=try t.patch(input,["economy","cash_minor_units"],.integer(5000))
            opening=try t.patch(opening,["economy","market_tick"],.integer(0))
            var closed=try t.patch(opening,["economy","cash_minor_units"],.integer(4990))
            closed=try t.patch(closed,["economy","market_tick"],.integer(1))
            closed=try t.patch(closed,["economy","computer_transfers"],.array([]))
            closed=try t.patch(closed,["economy","budget_review","weekly_payroll_minor_units"],.integer(0))
            closed=try t.patch(closed,["economy","ledger"],.array([.object(["tick":.integer(1),"category":.string("wages"),"amount_minor_units":.integer(-10),"balance_minor_units":.integer(4990),"description":.string("Explicit test debit")])]))
            let effect=try LocalWeeklyIntervalComputation.projectLedger(world:closed,originalMatchWorld:opening,sourceMatchOperationID:"unit")
            try t.check(effect["opening_balance_minor_units"] == .integer(5000),"independent opening5000")
            try t.check(effect["closing_balance_minor_units"] == .integer(4990),"independent closing4990")
            let broken=try t.patch(closed,["economy","ledger","0","balance_minor_units"],.integer(4991))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Accounts cash does not match ledger."),"bad closing cash"){_=try LocalWeeklyIntervalComputation.projectLedger(world:broken,originalMatchWorld:opening,sourceMatchOperationID:"unit")}
        }
        try t.test("035 contract pending gate excludes youth and stale current intervals") {
            let p=input.state["players"]!.array!.first{$0["club_key"]==input.state["human_club_key"]}!,key=Int(p["player_key"]!.integer!),index=input.state["players"]!.array!.firstIndex{$0["player_key"]==p["player_key"]}!
            var youth=try t.patch(input,["players",String(index),"age"],.integer(17))
            youth=try t.patch(youth,["players",String(index),"contract","expires_tick"],.integer(0))
            try t.expect(LocalIntervalComputationFailure.notCurrent("Only your own expired senior contract can be resolved here."),"youth not senior decision"){_=try LocalClubDecisionComputation.pendingTarget(world:youth,decision:.releaseExpired(playerKey:key))}
            let trial:V = .object(["trialist_key":.string("native-trial"),"review_pending":.integer(1),"trial_matches_remaining":.integer(1),"trial_matches_completed":.integer(1)])
            let malformed=try t.patch(input,["living","youth","trialists"],.array([trial]))
            try t.expect(LocalIntervalComputationFailure.invalidEvidence("Invalid academy review flag."),"Boolean academy gate"){_=try LocalClubDecisionComputation.pendingTarget(world:malformed,decision:.retainTrialist(key:"native-trial"))}
        }
        try t.test("032 CompleteSeason summary is sparse report count and not annual rollover") {
            var w=try t.patch(input,["calendar","stage"],.string("season-complete-v2"))
            for name in ["FA Cup","League Cup"]{w=try t.patch(w,["cups",name,"winner"],.integer(0))}
            w=try t.patch(w,["national_exchange"],.object(["promoted":.integer(0),"relegated":.integer(1)]))
            w=try t.patch(w,["match_reports"],.object(["6":.object(["label":.string("explicit summary input")])]))
            let result=try LocalCompleteSeasonComputation.complete(state:t.europe(w),cupOrder:["League Cup","FA Cup"],careerSeason:7)
            try t.check(result.gameWeek==52 && result.summary["season"] == .integer(7),"service summary args and week52")
            try t.check(result.summary["matches_completed"] == .integer(1),"sparse key6 counts one report")
            try t.check(result.state.world==w,"completed no-op does not run annual or rollover")
            try t.check(result.cupOrder==["League Cup","FA Cup"],"explicit reverse order survives summary")
        }
    }
}
