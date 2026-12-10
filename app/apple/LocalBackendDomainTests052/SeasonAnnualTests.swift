import Foundation

enum SeasonAnnualTests {
    typealias V=DomainValue
    static func run(_ t:BackendDomainTestSupport)throws {
        let base=try t.normal(),before=base
        try t.test("028 completed marker is exact value no-op with reversed cup order") {
            let w=try t.patch(base,["calendar","stage"],.string("season-complete-v2")),order=["League Cup","FA Cup"]
            let result=try LocalSeasonRuntime.complete(state:t.europe(w),cupOrder:order)
            try t.check(result.state.world==w,"complete marker does not simulate or normalize")
            try t.check(result.cupOrder==order,"explicit reverse cup order retained")
            try t.check(result.state.competitionOrder == (try t.europe(w)).competitionOrder,"Europe sidecar retained")
        }
        try t.test("028 rollover refuses an unfinished season without repairing stage") {
            try t.expect(LocalSeasonRuntime.Failure.seasonNotComplete,"rollover phase"){_=try LocalSeasonRuntime.rollover(state:t.europe(base),cupOrder:t.cups(base))}
            try t.check(base==before,"failed rollover leaves caller unchanged")
        }
        try t.test("033 cup refresh preserves existing order and appends only missing competitions") {
            let reversed=["League Cup","FA Cup"]
            let retained=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:base,cupOrder:reversed))
            try t.check(retained.cupOrder==reversed,"existing cup positions never sorted")
            let missing=try t.patch(base,["cups"],.object([:]))
            let appended=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:missing,cupOrder:[]))
            try t.check(appended.cupOrder==["FA Cup","League Cup"],"source FA then League append order")
            try t.check(missing.state["cups"] == .object([:]),"scheduler caller not initialized in place")
        }
        try t.test("028 league honour idempotence is season and division specific") {
            let first=try LocalClubSeasonRecords.recordLeagueWinner(world:base,division:"Premier League",clubKey:0)
            let record=first.state["club_records"]?.array?.first ?? first.state["club_records"]?["0"]
            try t.check(record?["league_wins"] == .integer(1),"one league honour")
            try t.check(record?["honours"] == .array([.string("1:Premier League")]),"source honour identity")
            try t.check(try LocalClubSeasonRecords.recordLeagueWinner(world:first,division:"Premier League",clubKey:0)==first,"same honour not duplicated")
            try t.check(base==before,"winner input untouched")
        }
        let small=try t.edit(base){w in
            w["clubs"] = .array(Array(w["clubs"]!.array!.prefix(2)))
            w["players"] = .array(w["players"]!.array!.filter{($0["club_key"]?.integer ?? 999)<2})
            w["fixtures"] = .array([]);w["cups"] = .object([:]);w["european_competitions"] = .object([:])
            w["divisions"] = .array([.object(["name":.string("League Two"),"country":.string("England"),"clubs":.array([.integer(0),.integer(1)])])])
            w["tables"] = .array([.object(["points":.integer(1),"goals_for":.integer(1),"goals_against":.integer(3)]),.object(["points":.integer(7),"goals_for":.integer(5),"goals_against":.integer(1)])])
            w.removeValue(forKey:"club_records")
        }
        try t.test("028 season history ranks concrete standings without inventing league honours") {
            let result=try LocalClubSeasonRecords.recordSeason(world:small),records=result.state["club_records"]!.array!
            try t.check(records[1]["season_history"]?.array?.last?["position"] == .integer(1),"seven points leads division")
            try t.check(records[0]["season_history"]?.array?.last?["position"] == .integer(2),"one point is second")
            try t.check(records[1]["season_history"]?.array?.last?["points"] == .integer(7),"history stores actual points")
            try t.check(records[1]["league_wins"] == .integer(0),"recordSeason does not grant winner honour")
            try t.check(try LocalClubSeasonRecords.recordSeason(world:result)==result,"same season history not duplicated")
        }
        try t.test("028 annual history retains newest hundred and checks numeric bounds") {
            let initial=try LocalClubSeasonRecords.recordSeason(world:small)
            let history=(1...101).map{V.object(["season":.integer(Int64(-$0)),"division":.string("League Two"),"position":.integer(16),"fa_cup":.object(["result":.string("did-not-enter")]),"league_cup":.object(["result":.string("did-not-enter")])])}
            let withHistory=try t.patch(initial,["club_records","0","season_history"],.array(history))
            let result=try LocalClubSeasonRecords.recordSeason(world:withHistory)
            try t.check(result.state["club_records"]?.array?.first?["season_history"]?.array?.count==100,"bounded history")
            try t.check(result.state["club_records"]?.array?.first?["season_history"]?.array?.last?["season"] == .integer(1),"current season retained last")
            let huge=try t.patch(small,["calendar","season"],.integer(Int64.max))
            try t.expect(LocalClubSeasonRecords.Failure.arithmeticOverflow,"records overflow"){_=try LocalClubSeasonRecords.recordSeason(world:huge)}
        }
        try t.test("030 retirement threshold and explicit flag are independently observable") {
            try t.check(try LocalLivingAnnualLifecycle.retiresThisSeason(player:.object(["age":.integer(35),"player_key":.integer(0)])),"age35/key0 retires")
            try t.check(!(try LocalLivingAnnualLifecycle.retiresThisSeason(player:.object(["age":.integer(35),"player_key":.integer(1)]))),"age35/key1 has another season")
            try t.check(try LocalLivingAnnualLifecycle.retiresThisSeason(player:.object(["age":.integer(19),"player_key":.integer(1),"retiring_this_season":.bool(true)])),"explicit retirement respected")
            try t.expect(LocalLivingAnnualLifecycle.Failure.unsupportedShape,"retirement shape"){_=try LocalLivingAnnualLifecycle.retiresThisSeason(player:.string("bad"))}
        }
        try t.test("030 annual advances player history and age without season rollover") {
            // Labelled derived input: nonretiring player0 age22, no change to expected outcomes.
            var w=try t.patch(base,["players","0","age"],.integer(22))
            w=try t.patch(w,["players","0","retiring_this_season"],.bool(false))
            let original=w,result=try LocalLivingAnnualLifecycle.advanceSeason(state:t.europe(w),cupOrder:t.cups(w),catalogue:t.catalogue)
            try t.check(t.player(result.world,0)?["age"] == .integer(23),"surviving player ages once")
            try t.check(t.player(result.world,0)?["player_history"]?.array?.last?["season"] == .integer(1),"old-season history appended")
            try t.check(result.world.state["calendar"]?["season"] == .integer(1),"annual is not rollover")
            try t.check(result.world.state["fixtures"]==original.state["fixtures"],"annual does not regenerate fixtures")
            try t.check(w==original,"annual caller immutable")
        }
        try t.test("030 malformed order fails before annual mutation") {
            try t.expect(LocalLivingAnnualLifecycle.Failure.invalidCupOrder,"annual cup order"){_=try LocalLivingAnnualLifecycle.advanceSeason(state:t.europe(base),cupOrder:["FA Cup","FA Cup"],catalogue:t.catalogue)}
        }
    }
}
