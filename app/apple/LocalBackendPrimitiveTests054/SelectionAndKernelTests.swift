import Foundation

enum SelectionAndKernelTests {
    typealias V=PrimitiveValue
    static func run(_ t:BackendPrimitiveTestSupport)throws {
        var world=t.base;let home=try t.select(&world,0),away=try t.select(&world,1),original=world
        try t.test("selection gives legal distinct source XI and at most five bench players") {
            var selectedWorld=world;let raw=try LocalSeasonSelection.selection(world:&selectedWorld,clubKey:0)
            try t.check(Set(raw.object!.keys)==["starting","bench","formation","mentality","tactics","individual_tactics"],"exact six-field selection DTO")
            try LocalLineupValidator.validate(world:world,clubKey:0,starting:home.starting,bench:home.bench,formation:home.formation)
            try t.check(home.starting.count==11 && home.bench.count<=5 && Set(home.starting+home.bench).count==home.starting.count+home.bench.count,"legal selected squad")
            try t.check(world==original,"valid selector needs no emergency mutations")
        }
        try t.test("lineup count formation duplicate and stale errors are exact") {
            try t.equalError(LocalLineupValidator.Failure.unsupportedFormation,"unknown formation"){try LocalLineupValidator.validate(world:world,clubKey:0,starting:home.starting,bench:[],formation:"invented")}
            try t.equalError(LocalLineupValidator.Failure.startingCount,"ten starters"){try LocalLineupValidator.validate(world:world,clubKey:0,starting:Array(home.starting.prefix(10)),bench:[],formation:home.formation)}
            try t.equalError(LocalLineupValidator.Failure.benchCount,"six bench"){try LocalLineupValidator.validate(world:world,clubKey:0,starting:home.starting,bench:[100,101,102,103,104,105],formation:home.formation)}
            try t.equalError(LocalLineupValidator.Failure.duplicatePlayer,"duplicate bench"){try LocalLineupValidator.validate(world:world,clubKey:0,starting:home.starting,bench:[home.starting[0]],formation:home.formation)}
            var stale=home.starting;stale[1]=999999
            try t.equalError(LocalLineupValidator.Failure.stalePlayer,"stale key"){try LocalLineupValidator.validate(world:world,clubKey:0,starting:stale,bench:[],formation:home.formation)}
        }
        try t.test("lineup injury registration reserve and ownership gates preserve input") {
            let key=home.starting[0],index=world.state["players"]!.array!.firstIndex{$0["player_key"] == .integer(Int64(key))}!,name=t.player(world,key)!["name"]!.string!
            let injured=try t.patch(world,["players",String(index),"injury_matches"],.integer(1))
            try t.equalError(LocalLineupValidator.Failure.unavailable(name),"injury"){try LocalLineupValidator.validate(world:injured,clubKey:0,starting:home.starting,bench:[],formation:home.formation)}
            let unregistered=try t.patch(world,["players",String(index),"registered"],.bool(false))
            try t.equalError(LocalLineupValidator.Failure.notRegistered(name),"registration"){try LocalLineupValidator.validate(world:unregistered,clubKey:0,starting:home.starting,bench:[],formation:home.formation)}
            let reserve=try t.patch(world,["players",String(index),"squad_status"],.string("reserve"))
            try t.equalError(LocalLineupValidator.Failure.reserveSquad(name),"reserve"){try LocalLineupValidator.validate(world:reserve,clubKey:0,starting:home.starting,bench:[],formation:home.formation)}
            let foreign=try t.patch(world,["players",String(index),"club_key"],.integer(1))
            try t.equalError(LocalLineupValidator.Failure.wrongClub,"wrong owner"){try LocalLineupValidator.validate(world:foreign,clubKey:0,starting:home.starting,bench:[],formation:home.formation)}
            try t.check(world==original,"all caller worlds immutable")
        }
        try t.test("human shortage throws but AI shortage appends real emergency profiles") {
            let short=try t.edit(world){w in var kept=0;w["players"] = .array(w["players"]!.array!.filter{p in if p["club_key"] != .integer(0){return true};kept+=1;return kept<=10})}
            var human=short
            try t.equalError(LocalSeasonSelection.Failure.insufficientHumanSquad,"human shortage"){_=try LocalSeasonSelection.selection(world:&human,clubKey:0)}
            try t.check(human==short,"human receives no fake emergency replacements")
            var ai=try t.edit(world){w in w["players"] = .array(w["players"]!.array!.filter{$0["club_key"] != .integer(1)})}
            let prior=Set(ai.state["players"]!.array!.compactMap{$0["player_key"]?.integer}),selected=try t.select(&ai,1),new=ai.state["players"]!.array!.filter{!prior.contains($0["player_key"]!.integer!)}
            try t.check(selected.starting.count==11 && !new.isEmpty,"AI shortage filled by actual selector")
            try t.check(new.allSatisfy{$0["club_key"] == .integer(1) && $0["registered"] == .bool(true) && $0["contract"]?.object != nil},"emergency owner registration and contract fields")
            try t.check(Set(new.compactMap{$0["player_key"]?.integer}).count==new.count,"new emergency IDs unique")
        }
        try t.test("formation tactics confidence and strength expose real support contracts") {
            for formation in LocalMatchRules.supportedFormations {let roles=LocalMatchRules.roles(for:formation);try t.check(roles.count==11 && roles.first=="Goalkeeper","all19 formation roles")}
            let tactics=LocalTeamTactics.normalize(["passing":"long-passes","invented":"ignored"])
            try t.check(tactics.count==7 && tactics["passing"]=="long-passes" && tactics["invented"]==nil,"actual seven tactic keys")
            try t.check(LocalMatchRules.suitability(natural:"Centre back",assigned:"Centre back").percent==100,"natural role")
            try t.check(LocalMatchRules.suitability(natural:"Goalkeeper",assigned:"Striker").label=="Unsuitable","goalkeeper mismatch")
            try t.check(LocalMatchRules.effectiveConfidence(229)==229 && LocalMatchRules.effectiveConfidence(230)==230 && LocalMatchRules.effectiveConfidence(255)==205,"high-confidence damping boundary")
            let strength=try LocalTeamStrength.calculate(world:world,starting:home.starting,formation:home.formation,home:true)
            try t.check(strength.diagnostics.count==11 && strength.total>=0,"actual strength diagnostics for XI")
        }
        try t.test("skill profiles retain partial overrides and distinguish real exceptional talent") {
            var ordinary=t.player(world,home.starting[0])!.object!;ordinary["attributes"] = .object(["Shot stopping":.integer(500),"Tackling":.string("-5")])
            let attributes=LocalMatchSkills.attributes(ordinary)
            try t.check(attributes.count==22 && attributes["Shot stopping"]==100 && attributes["Tackling"]==1,"partial overrides clamp independently")
            let common:[String:V] = ["ability":.integer(100),"potential":.integer(200)]
            var exceptional=common;exceptional["development_profile"] = .string("wunder-kid")
            try t.check(LocalMatchSkills.matchAbility(common)==100 && LocalMatchSkills.matchAbility(exceptional)==125,"concrete extraordinary match-ability example")
        }
        try t.test("international windows use actual competition rounds and missing active fixture is no-op") {
            try t.check(LocalLineupValidator.isInternationalWindow(["competition":.string("FA Cup"),"round":.integer(5)]),"FA semifinal window")
            try t.check(!LocalLineupValidator.isInternationalWindow(["competition":.string("FA Cup"),"round":.integer(7)]),"FA final excluded")
            try t.check(LocalLineupValidator.isInternationalWindow(["competition":.string("Premier League"),"round":.integer(8)]),"league round8 window")
            try t.check(!LocalLineupValidator.isInternationalWindow(["competition":.string("European Cup"),"round":.integer(8),"knockout":.bool(true)]),"knockout excluded")
            try t.check(try LocalLineupValidator.calledUpPlayers(world:world).isEmpty,"no active fixture no callup projection")
        }
        try t.test("attempt resolver invalid attempts never award goals and overflow does not draw") {
            for seed in 0..<32 {var rng=SeededRandom(seed:Int64(seed));let outcome=try LocalAttemptResolver.resolve(attempt:200,block:30,accuracy:200,goalkeeper:30,rng:&rng,valid:false,deflectionCanBecomeOwnGoal:true);try t.check(outcome != .goal && outcome != .ownGoal,"invalid attempt no scoring")}
            var rng=SeededRandom(seed:9);let before=rng.state
            try t.expect(SeededRandom.RandomFailure.self,"attacker sum overflow",matches:{if case .intervalOverflow=$0{return true};return false}){_=try LocalAttemptResolver.attackerWins(Int.max,Int.max,rng:&rng)}
            try t.check(rng.state==before,"overflow before random draw")
        }
        try t.test("goal assist excludes scorer and direct attempts do not draw an assist") {
            var rng=SeededRandom(seed:5);let before=rng.state
            try t.check(try LocalGoalPatterns.assist(type:.penalty,playerKeys:[0,1],roles:[0:"Striker",1:"Left midfield"],scorer:0,rng:&rng)==nil,"penalty no assist")
            try t.check(rng.state==before,"no assist no draw")
            let assist=try LocalGoalPatterns.assist(type:.crossFromLeft,playerKeys:[0,1],roles:[0:"Striker",1:"Left midfield"],scorer:0,rng:&rng)
            try t.check(assist==1,"only eligible non-scorer chosen")
        }
        print("INPUT actual compatibility kernel; no expected score or trace")
        let compatibility=try LocalCompatibilityMatch.play(world:world,homeClubKey:0,awayClubKey:1,home:home,away:away,seed:314)
        try t.test("compatibility fixed seed determinism and internal score possession identity") {
            let repeated=try LocalCompatibilityMatch.play(world:world,homeClubKey:0,awayClubKey:1,home:home,away:away,seed:314)
            try t.check(repeated==compatibility,"whole native result deterministic")
            try t.check(compatibility["result_source"] == .string("engine_final_state"),"actual engine result source")
            try t.check(compatibility["goals"]!.array!.count==Int(compatibility["home_goals"]!.integer!+compatibility["away_goals"]!.integer!),"score agrees with actual goals")
            let homePossession=compatibility["statistics"]!["home"]!["possession"]!.integer!,awayPossession=compatibility["statistics"]!["away"]!["possession"]!.integer!
            try t.check(homePossession+awayPossession==100,"possession conserved")
            try t.check(compatibility["frames"]?.array?.count==compatibility["timeline"]?.array?.count,"legacy reconstructed frame contract")
            try t.check((0...65535).contains(compatibility["final_seed"]!.integer!),"bounded final stream state")
            try t.check(world==original,"compatibility caller not mutated")
        }
        print("INPUT actual spatial kernel full capture; no canned replay")
        let spatial=try LocalSpatialMatch.play(world:world,homeClubKey:0,awayClubKey:1,home:home,away:away,seed:314)
        try t.test("spatial full frames keep ten ticks per second and actual score") {
            let frames=spatial["frames"]!.array!,ticks=frames.map{$0["tick"]!.integer!}
            try t.check(spatial["engine_version"] == .string("spatial_v1") && !frames.isEmpty,"real spatial output")
            try t.check(zip(ticks,ticks.dropFirst()).allSatisfy{$0.0<=$0.1},"nondecreasing frame ticks including phase boundaries")
            try t.check(frames.allSatisfy{$0["match_second"]!.integer! == $0["tick"]!.integer!/10},"ten tick timeline format")
            try t.check(spatial["home_goals"]==compatibility["home_goals"] && spatial["away_goals"]==compatibility["away_goals"],"spatial replay preserves compatibility score")
            try t.check(world==original,"spatial caller unchanged")
        }
        try t.test("spatial full frame ball and active players stay inside authoritative pitch") {
            for frame in spatial["frames"]!.array! {
                for field in ["x","y"]{try t.check((0...100).contains(frame["ball"]![field]!.integer!),"ball percent bounds")}
                for player in frame["players"]!.array!{try t.check((0...100).contains(player["x"]!.integer!) && (0...100).contains(player["y"]!.integer!),"active player percent bounds")}
            }
        }
        try t.test("spatial packed capture preserves actual simulation and five-field player tuples") {
            let packedHome=LocalMatchSelection(starting:home.starting,bench:home.bench,formation:home.formation,mentality:home.mentality,tactics:home.tactics,individualTactics:home.individualTactics,plannedSubstitutions:home.plannedSubstitutions,userControlled:home.userControlled,compactFrames:true)
            let packed=try LocalSpatialMatch.play(world:world,homeClubKey:0,awayClubKey:1,home:packedHome,away:away,seed:314)
            try t.check(packed["home_goals"]==spatial["home_goals"] && packed["away_goals"]==spatial["away_goals"] && packed["final_seed"]==spatial["final_seed"],"capture packing does not alter simulation/RNG")
            try t.check(packed["frames"]!.array!.allSatisfy{$0["players_packed"] == .bool(true) && $0["players"]!.array!.count%5==0 && $0["players"]!.array!.allSatisfy{$0.integer != nil}},"five integer fields per packed player")
        }
        try t.test("report public modes retain score while stored report keeps private identities") {
            let prepared=try LocalMatchReportProjection.prepare(spatial),fixture:V = .object(["competition":.string("Pre-season friendly"),"round":.integer(1),"date":.string("2026-07-11")])
            let stored=try LocalMatchReportProjection.stored(prepared.result,fixture:fixture,fixtureIndex:-4)
            try t.check(stored["report_version"] == .integer(2) && stored["frames"]==nil && stored["diagnostics"]==nil,"bounded retained report fields")
            try t.check(stored["ratings"]!.array!.contains{$0["player_key"] != nil},"retained actual player identity")
            for mode in LocalPlaybackMode.allCases {
                let publicReport=try LocalMatchReportProjection.publicReport(prepared,result:prepared.result,mode:mode)
                try t.check(publicReport["home_goals"]==spatial["home_goals"] && publicReport["away_goals"]==spatial["away_goals"],"mode score unchanged")
                try t.check(publicReport["ratings"]!.array!.allSatisfy{$0["player_key"]==nil},"public mode strips player keys")
            }
        }
        try t.test("fitness actual conditional precedence covers used sub new existing injury and rest") {
            let fixturePlayers:[V] = (0..<6).map { i in
                let club:Int64 = i == 5 ? 1:0
                let fitness:Int64 = i == 0 ? 30:(i == 4 ? 250:200)
                let injury:Int64 = i == 3 ? 3:0
                let row:[String:V] = ["player_key":.integer(Int64(i)),"club_key":.integer(club),"fitness":.integer(fitness),"injury_matches":.integer(injury)]
                return .object(row)
            }
            let input=try LocalWorldState(state:.object(["players":.array(fixturePlayers)]))
            let result:V = .object(["substitutions":.array([.object(["side":.string("away"),"player_key":.integer(1)])]),"injuries":.array([.object(["side":.string("away"),"player_key":.integer(2)])])])
            let output=try LocalPlayerFitness.settle(input,clubKey:0,starting:[0],result:result,side:"away"),players=output.state["players"]!.array!
            try t.check(players[0]["fitness"] == .integer(20) && players[1]["fitness"] == .integer(186),"participant clamp and used substitute")
            try t.check(players[2]["fitness"] == .integer(165) && players[2]["injury_matches"] == .integer(2),"new injury precedence")
            try t.check(players[3]["fitness"] == .integer(200) && players[3]["injury_matches"] == .integer(2),"existing injury serves without rest recovery")
            try t.check(players[4]["fitness"] == .integer(255) && players[5]==input.state["players"]!.array![5],"rest cap and other club unchanged")
            try t.check(LocalPlayerFitness.label(220)=="Excellent" && LocalPlayerFitness.label(219)=="Very good" && LocalPlayerFitness.label(79)=="Terrible","condition label boundaries")
        }
        try t.test("U18 development refreshes old attributes and adult friendly stays unchanged") {
            var w=try t.patch(world,["players","0","age"],.integer(17));w=try t.patch(w,["players","0","ability"],.integer(90));w=try t.patch(w,["players","0","maximum_ability"],.integer(90));w=try t.patch(w,["players","0","potential"],.integer(94));w=try t.patch(w,["players","0","attributes"],.string("old-derived-input-not-expected"));w=try t.patch(w,["players","1","age"],.integer(25))
            let result=try LocalPostMatchDevelopment.apply(w,result:.object(["ratings":.array([.object(["player_key":.integer(0)]),.object(["player_key":.integer(1)])])]),friendly:true)
            try t.check(t.player(result,0)?["ability"] == .integer(94) && t.player(result,0)?["maximum_ability"] == .integer(94),"U18 potential cap")
            try t.check(t.player(result,0)?["attributes"] != t.player(w,0)?["attributes"],"attributes regenerated rather than old overlay")
            try t.check(t.player(result,1)==t.player(w,1),"adult friendly participant unchanged")
            var keeper=try t.patch(w,["players","0","age"],.integer(19));keeper=try t.patch(keeper,["players","0","position"],.string("Goalkeeper"));keeper=try t.patch(keeper,["players","0","potential"],.integer(110))
            let developed=try LocalPostMatchDevelopment.apply(keeper,result:.object(["ratings":.array([.object(["player_key":.integer(0)])])]),friendly:false)
            try t.check(t.player(developed,0)?["maximum_ability"] == .integer(91),"competitive young goalkeeper gains one maximum point")
            try t.check(LocalPostMatchDevelopment.ageAdjustedAbility(maximum:160,age:26,peakAge:26)==160 && LocalPostMatchDevelopment.ageAdjustedAbility(maximum:160,age:22,peakAge:26)==140,"concrete peak and youth age-curve examples")
        }
    }
}
