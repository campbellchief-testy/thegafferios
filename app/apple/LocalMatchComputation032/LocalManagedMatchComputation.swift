import Foundation

/// Full source match world/report computation. Persistence, receipts and idempotent admission are separate.
public enum LocalManagedMatchComputation {
    public enum Failure:Error,Equatable {
        case missingFixture,completedFixture,interactiveFixtureRequired,malformedWorld,unsupportedShape,unsupportedDate,invalidCupOrder,unsupportedCupTraversalOrder,arithmeticOverflow
        public var message:String{switch self{case .missingFixture:return "The selected fixture does not exist.";case .completedFixture:return "This fixture has already been completed.";case .interactiveFixtureRequired:return "Only your club fixtures can be played interactively.";case .unsupportedCupTraversalOrder:return "The reached cup mutation requires the currently supported FA Cup then League Cup traversal order.";default:return "Unsupported local match computation input."}}
    }
    public struct CareerMetadata:Equatable {public let gameWeek:Int;public let season:Int?}
    public struct Result {
        public let state:LocalEuropeanCompetitionState
        public let cupOrder:[String]
        public let planOrder:[String]
        public let report:LocalJSONValue
        public let compact:LocalJSONValue
        public let fixture:LocalJSONValue
        public let matchSeed:Int64
        public let metadata:CareerMetadata
    }
    public static func play(state input:LocalEuropeanCompetitionState,cupOrder inputCups:[String],planOrder inputPlans:[String],fixtureIndex:Int,selection supplied:LocalMatchSelection,mode:LocalPlaybackMode,catalogue:LocalCountryCatalogue)throws->Result {
        try M032.validate(input.world);try M032.validateOrders(input.world,cups:inputCups,plans:inputPlans)
        var world=try M032.compactHistory(input.world),cups=inputCups,plans=inputPlans,europe=input.competitionOrder
        try M032.requireDomesticOrder(world,cups)
        world=try LocalDomesticCupRuntime.ensureInitialDraws(world:world);cups=try M032.cupOrder(after:world,previous:cups)
        let initialized=try LocalEuropeanCompetitionRuntime.initialize(state:LocalEuropeanCompetitionState(world:world,competitionOrder:europe));world=initialized.world;europe=initialized.competitionOrder
        let friendly=fixtureIndex<0,fixture:LocalJSONValue
        if friendly{guard let f=try M032.friendly(world,fixtureIndex) else{throw Failure.missingFixture};fixture=f}
        else{let fixtures=try M032.list(world.state["fixtures"]);guard fixtures.indices.contains(fixtureIndex),fixtures[fixtureIndex].object != nil else{throw Failure.missingFixture};fixture=fixtures[fixtureIndex]}
        guard fixture["home_goals"] == .null else{throw Failure.completedFixture}
        guard fixture["date"]?.string != nil,fixture["competition"]?.string != nil,fixture["round"]?.integer != nil else{throw Failure.unsupportedShape}
        let human=try M032.int(world.state["human_club_key"])
        var living=LocalLivingCareer(world:world,catalogue:catalogue);try living.ensure();world=try living.snapshot()
        let previousNews=try M032.list(world.state["living"]?["manager_news"]),matchWeek=try LocalMatchCalendar.seasonWeek(world:world,date:fixture["date"]!.string!)
        let home=try M032.int(fixture["home_club_key"]),away=try M032.int(fixture["away_club_key"]),managed=home==human || away==human,cupFinal=try LocalDomesticCupRuntime.isFinal(fixture:fixture)
        let neutral = managed ? false:try LocalDomesticCupRuntime.isWatchableFinal(fixture:fixture),completes=fixture["competition"] == .string("European Cup") && cupFinal
        let division=try M032.list(world.state["divisions"]).first{$0["name"] == fixture["competition"]}
        let finalLeague:Bool
        if managed,division != nil{finalLeague = !(try M032.list(world.state["fixtures"])).contains{candidate in candidate != fixture && candidate["competition"] == fixture["competition"] && candidate["home_goals"] == .null && (candidate["home_club_key"] == M032.n(human) || candidate["away_club_key"] == M032.n(human))}}else{finalLeague=false}
        guard managed || neutral else{throw Failure.interactiveFixtureRequired}
        try LocalMatchCalendar.assertFixtureSequence(world:world,fixtureIndex:fixtureIndex,isFriendly:friendly)
        if !friendly{try M032.change(&world){$0["active_fixture_index"]=M032.n(fixtureIndex)}}
        let rawHome=home==human && !neutral ? supplied:try M032.selection(LocalSeasonSelection.selection(world:&world,clubKey:home))
        let rawAway=away==human && !neutral ? supplied:try M032.selection(LocalSeasonSelection.selection(world:&world,clubKey:away))
        let homeSelection=M032.controlled(rawHome,home==human && !neutral),awaySelection=M032.controlled(rawAway,away==human && !neutral)
        if managed{world=try LocalSelectionConfidenceResponse.apply(world:world,clubKey:human,selection:supplied)}
        guard let base=world.state["base_seed"]?.integer else{throw Failure.malformedWorld}
        let seed=M032.seed(base,friendly ? "friendly":"fixture",friendly ? try M032.add(fixtureIndex,4):fixtureIndex),twoLeg=try LocalEuropeanCompetitionRuntime.decidingLegContext(world:world,fixture:fixture)
        let raw=try LocalSpatialMatch.play(world:world,homeClubKey:home,awayClubKey:away,home:homeSelection,away:awaySelection,seed:seed,knockout:LocalSeasonSupport028.truth(fixture["knockout"]),twoLegContext:twoLeg)
        let prepared=try LocalMatchReportProjection.prepare(raw);var result=try M032.fields(prepared.result)
        result["stadium"]=LocalStadiumPresentation.forMatch(club:try M032.club(world,home),fixture:fixture)
        let lineups:LocalJSONValue = .object(["home":try LocalMatchReportProjection.lineup(world:world,selection:homeSelection),"away":try LocalMatchReportProjection.lineup(world:world,selection:awaySelection)])
        if managed{let ratings=try M032.list(result["ratings"]).map{rating in (try M032.int(rating["player_key"]),rating["rating_tenths"]!)};try M032.change(&world){$0["last_managed_selection"] = .object(["starting":.array(supplied.starting.map(M032.n)),"bench":.array(supplied.bench.map(M032.n)),"ratings":M032.keyedValues(ratings)])}}
        var stored=try M032.fields(LocalMatchReportProjection.stored(.object(result),fixture:fixture,fixtureIndex:fixtureIndex))
        if managed {
            let side=home==human ? "home":"away",selected=home==human ? homeSelection:awaySelection,players=try M032.list(world.state["players"])
            let byKey=Dictionary(uniqueKeysWithValues:try players.map{(try M032.int($0["player_key"]),$0)})
            let names=try selected.starting.map{key->(Int,LocalJSONValue) in guard let name=byKey[key]?["name"] else{throw Failure.unsupportedShape};return(key,name)}
            stored["live_management"] = .object(["side":.string(side),"season":world.state["calendar"]!["season"]!,"formation":.string(selected.formation),"lineup":.array(selected.starting.map(M032.n)),"bench":.array(selected.bench.map(M032.n)),"tactics":.object(selected.tactics.mapValues(LocalJSONValue.string)),"engine_names":M032.keyedValues(names),"substitutions_used":.integer(0),"adjustments":.array([])])
        }
        world=try LocalPostMatchDevelopment.apply(world,result:.object(result),friendly:friendly)
        if managed && !friendly{let updated=try LocalPlayerDevelopmentPlans.recordMatch(state:LocalPlayerDevelopmentPlanState(world:world,planOrder:plans),result:.object(result),fixtureIndex:fixtureIndex);world=updated.world;plans=updated.planOrder}
        if managed{try M032.change(&world){$0["managed_matches_played"]=M032.n(try M032.add(M032.int($0["managed_matches_played"],default:0),1))};living=LocalLivingCareer(world:world,catalogue:catalogue);try living.advanceTrialistsAfterMatch();world=try living.snapshot()}
        world=try LocalPlayerFitness.settle(world,clubKey:home,starting:homeSelection.starting,result:.object(result),side:"home")
        world=try LocalPlayerFitness.settle(world,clubKey:away,starting:awaySelection.starting,result:.object(result),side:"away")
        var boardReview:LocalHumanBoardAssessment.Review?
        if friendly {
            let slot=try M032.add(fixtureIndex,4)
            try M032.change(&world){w in var calendar=try M032.fields(w["calendar"]),results=calendar["friendly_results"] ?? .array([]),reports=calendar["friendly_match_reports"] ?? .array([]);try M032.put(&results,slot,.object(["home_club_key":M032.n(home),"away_club_key":M032.n(away),"home_goals":result["home_goals"]!,"away_goals":result["away_goals"]!]));try M032.put(&reports,slot,.object(stored));calendar["friendly_results"]=results;calendar["friendly_match_reports"]=reports;w["calendar"] = .object(calendar)}
        } else {
            try M032.change(&world){w in var fixtures=try M032.list(w["fixtures"]),f=try M032.fields(fixtures[fixtureIndex]);f["home_goals"]=result["home_goals"];f["away_goals"]=result["away_goals"];if LocalSeasonSupport028.truth(fixture["knockout"]) || twoLeg != nil && result["penalties"] != .null{f["winner_club_key"]=try M032.knockoutWinner(fixture,.object(result))};fixtures[fixtureIndex] = .object(f);w["fixtures"] = .array(fixtures)}
            world=try LocalCompetitiveRecord.record(world:world,fixtureIndex:fixtureIndex,result:.object(result),rankTables:false)
            try M032.requireDomesticOrder(world,cups)
            world=try LocalCPUCompetitionDays.completePlayedMatchdays(world:world,humanClubKey:human)
            world=try LocalDomesticCupRuntime.advanceCompletedRounds(world:world);cups=try M032.cupOrder(after:world,previous:cups)
            let advanced=try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:LocalEuropeanCompetitionState(world:world,competitionOrder:europe));world=advanced.world;europe=advanced.competitionOrder
            let hg=try M032.int(result["home_goals"]),ag=try M032.int(result["away_goals"]),won=home==human && hg>ag || away==human && ag>hg
            world=try LocalAIManagerAssessment.assess(world:world,catalogue:catalogue,date:fixture["date"]!.string!,preferredClubKey:won ? (home==human ? away:home):nil)
            if managed{try M032.change(&world){$0["active_fixture_index"]=M032.n(fixtureIndex)};let assessed=try LocalHumanBoardAssessment.assessAfterMatch(world:world,catalogue:catalogue,matchWeek:matchWeek);world=assessed.world;boardReview=assessed.review}
            try M032.change(&world){w in var reports=w["match_reports"] ?? .array([]);try M032.put(&reports,fixtureIndex,.object(stored));w["match_reports"]=reports}
        }
        try M032.change(&world){w in var c=try M032.fields(w["calendar"]);c["tick"]=M032.n(try M032.add(M032.int(c["tick"]),1));w["calendar"] = .object(c)}
        try LocalContractClock.advance(&world);living=LocalLivingCareer(world:world,catalogue:catalogue);try living.processExpiredContracts();world=try living.snapshot()
        let competition=fixture["competition"]!.string!,domesticWinner=world.state["cups"]?[competition]?["winner"]
        let winner=(domesticWinner != nil && domesticWinner != .null) ? domesticWinner:world.state["european_competitions"]?[competition]?["winner"]
        let cupWinner:LocalJSONValue
        if cupFinal,let key=winner?.integer{cupWinner=try M032.club(world,Int(key))["name"] ?? .null}else{cupWinner = .null}
        let completedFixture=friendly ? nil:M032.indexed(world.state["fixtures"],fixtureIndex),aggregate=completedFixture?["aggregate"] ?? .null,resolution=completedFixture?["resolved_by"] ?? .null
        var finance:LocalJSONValue = .null,seasonReview:LocalJSONValue = .null,careerSeason:Int?
        if completes {
            finance=try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            try M032.requireDomesticOrder(world,cups)
            let completed=try LocalSeasonRuntime.complete(state:LocalEuropeanCompetitionState(world:world,competitionOrder:europe));world=completed.world;europe=completed.competitionOrder
            let annual=try LocalLivingAnnualLifecycle.advanceSeason(state:LocalEuropeanCompetitionState(world:world,competitionOrder:europe),cupOrder:cups,catalogue:catalogue);world=annual.world;europe=annual.competitionOrder
            if let last=world.state["living"]?["manager"]?["history"]?.array?.last,let value=last.object{var review=value;review.removeValue(forKey:"board_grace_matches");review["next_season"]=M032.n(try M032.add(M032.int(world.state["calendar"]?["season"]),1));review["transfer_budget_minor_units"]=world.state["economy"]?["transfer_budget_minor_units"];review["wage_budget_minor_units"]=world.state["economy"]?["wage_budget_minor_units"];seasonReview = .object(review)}
            finance=try M032.seasonFinance(finance,world)
            living=LocalLivingCareer(world:world,catalogue:catalogue);try living.processExpiredContracts();world=try living.snapshot()
            try M032.requireDomesticOrder(world,cups)
            let rolled=try LocalSeasonRuntime.rollover(state:LocalEuropeanCompetitionState(world:world,competitionOrder:europe));world=rolled.world;europe=rolled.competitionOrder;cups=try M032.cupOrder(after:world,previous:cups)
            if var review=seasonReview.object{review["movements"]=world.state["last_season_movement"]?["divisions"] ?? .array([]);seasonReview = .object(review)}
            careerSeason=try M032.int(world.state["calendar"]?["season"])
        } else {
            let next=try LocalMatchCalendar.nextScheduledWeek(world:world,completedWeek:matchWeek);try M032.change(&world){w in var c=try M032.fields(w["calendar"]);c["week"]=M032.n(next);w["calendar"] = .object(c)}
        }
        try M032.change(&world){$0.removeValue(forKey:"active_fixture_index")}
        let progression=friendly || !managed || cupFinal ? .null:try M032.progression(world,fixtureIndex,human)
        let finalPosition:LocalJSONValue=finalLeague ? M032.n(try M032.int(M032.indexed(world.state["tables"],human)?["rank"])):.null
        let expectedPosition:LocalJSONValue=finalLeague ? M032.n(try M032.int(world.state["living"]?["board"]?["expected_league_position"],default:try M032.int(finalPosition))):.null
        let nextWeek=try M032.int(world.state["calendar"]?["week"]),news=try M032.list(world.state["living"]?["manager_news"]).filter{!previousNews.contains($0)}
        var report=try M032.fields(LocalMatchReportProjection.publicReport(prepared,result:.object(result),mode:mode))
        report["lineups"]=lineups;report["formations"] = .object(["home":.string(homeSelection.formation),"away":.string(awaySelection.formation)]);report["tactics"] = .object(["home":.object(homeSelection.tactics.mapValues(LocalJSONValue.string)),"away":.object(awaySelection.tactics.mapValues(LocalJSONValue.string))]);report["playback_mode"] = .string(mode.rawValue);report["fixture_index"]=M032.n(fixtureIndex);report["fixture_date"]=fixture["date"];report["competition"]=fixture["competition"];report["competition_round"]=fixture["round"];report["competition_leg"]=fixture["leg"] ?? .null
        if let context=twoLeg{report["aggregate_context"] = .object(["first_leg_home":M032.n(context.firstLegHome),"first_leg_away":M032.n(context.firstLegAway)])}else{report["aggregate_context"] = LocalEuropeanCompetitionRuntime.isEuropeanFixture(fixture:fixture) && fixture["leg"] == .integer(1) ? .object(["first_leg_home":.integer(0),"first_leg_away":.integer(0)]):.null}
        report["home_team_strength"]=result["diagnostics"]?["home"]?["raw_total"];report["away_team_strength"]=result["diagnostics"]?["away"]?["raw_total"];report["aggregate"]=aggregate;report["tie_resolved_by"]=resolution;report["neutral_final"] = .bool(neutral);report["cup_final"] = .bool(cupFinal);report["cup_winner"]=cupWinner;report["cup_progression"]=progression;report["season_advanced"] = .bool(completes);report["season_completed"] = .bool(completes);report["season_finance"]=finance;report["season_review"]=seasonReview;report["final_league_game"] = .bool(finalLeague);report["final_league_position"]=finalPosition;report["expected_league_position"]=expectedPosition;report["division_size"]=finalLeague ? M032.n(division?["clubs"]?.array?.count ?? 0):.null;report["relegation_places"]=finalLeague ? M032.n(competition == "League Two" ? 1:3):.null;report["match_week"]=M032.n(matchWeek);report["next_week"]=M032.n(nextWeek);report["manager_news"] = .array(news);report["board_review"]=M032.review(boardReview);report["season_narrative"]=managed ? world.state["living"]?["narrative"]?["current"] ?? .null:.null
        _=try LocalPlayerDevelopmentPlanState(world:world,planOrder:plans)
        return Result(state:try LocalEuropeanCompetitionState(world:world,competitionOrder:europe),cupOrder:cups,planOrder:plans,report:.object(report),compact:.object(stored),fixture:fixture,matchSeed:seed,metadata:CareerMetadata(gameWeek:completes ? 1:nextWeek,season:careerSeason))
    }
}
