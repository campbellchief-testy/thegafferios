import Foundation

enum ReadLiveSetupTests {
    typealias V=DomainValue
    static func liveWorld(_ t:BackendDomainTestSupport,aliases:V)throws->LocalWorldState {
        // Explicit synthetic stored-report INPUT for editing tests, never a claimed simulated result.
        try t.edit(t.base){w in
            var players=Array(w["players"]!.array!.prefix(12))
            for i in players.indices {var p=players[i].object!;p["name"] = .string("P\(i)");p["position"] = .string(i==0 ? "Goalkeeper":"Centre back");p["club_key"] = .integer(0);players[i] = .object(p)}
            w["players"] = .array(players)
            let lineup=[0]+Array(2...11),management:V = .object(["side":.string("home"),"season":.integer(1),"formation":.string("4-4-2-standard"),"lineup":.array(lineup.map{.integer(Int64($0))}),"bench":.array([.integer(1)]),"tactics":.object([:]),"engine_names":aliases,"substitutions_used":.integer(0),"adjustments":.array([])])
            var calendar=w["calendar"]!.object!;calendar["friendly_match_reports"] = .array([.object(["live_management":management,"extra_time":.bool(false),"home_goals":.integer(2),"away_goals":.integer(1),"frames":.array([.object(["sentinel":.string("untouched")])])])]);w["calendar"] = .object(calendar)
        }
    }
    static func run(_ t:BackendDomainTestSupport)throws {
        try t.test("049 countries source order and concrete playable-league examples") {
            let original=t.bundle.value,result=try LocalCareerSetup.project(bundle:t.bundle,catalogue:t.catalogue),leagues=result["leagues"]!.array!
            try t.check(result["countries"] == .array(t.catalogue.countries.map(\.jsonValue)),"complete source country order")
            try t.check(result["countries"]?.array?.contains{$0["code"] == .string("ENG") && $0["name"] == .string("England") && $0["playable"] == .bool(true)}==true,"England playable catalogue entry")
            try t.check(result["countries"]?.array?.contains{$0["code"] == .string("EUR") && $0["name"] == .string("Europe") && $0["playable"] == .bool(true)}==true,"Europe playable catalogue entry")
            try t.check(leagues.map{$0["name"]!} == ["Euro Super League","Premier League","Championship","League One","League Two"].map(V.string),"five source leagues in explicit order")
            try t.check(leagues.allSatisfy{$0["clubs"]?.array?.count==16},"sixteen clubs in each playable division")
            let euro=leagues[0]["clubs"]!.array!,premier=leagues[1]["clubs"]!.array!,championship=leagues[2]["clubs"]!.array!
            // Concrete behavioral assertions translated from CareerSetupControllerTest, not captured outputs.
            try t.check(euro[0]["name"] == .string("Juventus") && euro[0]["reputation"] == .string("World"),"source Juventus and reputation")
            try t.check(euro[6]["name"] == .string("Barcelona") && euro[6]["reputation"] == .string("World"),"named reputation override rule")
            try t.check(premier[0]["name"] == .string("Chelsea") && premier[2]["reputation"] == .string("Continental"),"original clubs and named tier")
            try t.check(championship[5]["reputation"] == .string("National") && championship[6]["reputation"] == .string("Regional"),"rank6 versus rank7 boundary")
            try t.check(leagues[0]["country"] == .string("Europe") && leagues.dropFirst().allSatisfy{$0["country"] == .string("England")},"league country labels")
            try t.check(t.bundle.value==original,"setup input immutable")
        }
        let normal=try t.normal(),original=normal
        try t.test("040 football endpoints are independent ephemeral reads") {
            let all=try LocalPreparedFootballReads.football(state:t.europe(normal),cupOrder:t.cups(normal))
            try t.check(Set(all.object!.keys)==["club","squad","divisions","fixtures","calendar"],"five DATA families")
            try t.check(all["club"] == (try LocalPreparedFootballReads.club(world:normal)),"club direct and composed agree")
            try t.check(all["squad"] == (try LocalPreparedFootballReads.squad(state:LocalDomesticCupState(world:normal,cupOrder:t.cups(normal)))),"squad prepared independently")
            try t.check(all["squad"]?["players"]?.array?.count==20,"actual twenty-player source squad")
            try t.check(all["club"]?["club"]?["source_name"]==nil && all["club"]?["club"]?["strength"]==nil,"club private fields omitted")
            try t.check(normal==original,"all endpoint preparation leaves caller untouched")
        }
        try t.test("040 squad can prepare domestic without global Europe normalization") {
            let w=try t.patch(normal,["european_competitions"],.null),before=w
            let squad=try LocalPreparedFootballReads.squad(state:LocalDomesticCupState(world:w,cupOrder:t.cups(w)))
            try t.check(squad["players"]?.array?.count==20,"squad does not require Europe initialized")
            try t.check(w==before && w.state["european_competitions"] == .null,"source Europe remains null")
            let fixtures=try LocalPreparedFootballReads.fixtures(state:LocalEuropeanCompetitionState(world:w,competitionOrder:[]),cupOrder:t.cups(w))
            try t.check(fixtures["fixtures"]?.array?.isEmpty==false,"calendar endpoint prepares required competitions on its own copy")
            try t.check(w==before,"calendar preparation also read-pure")
        }
        try t.test("040 sparse division tables require actual keys not dense padding") {
            let rows=normal.state["tables"]!.array!
            let w=try t.edit(normal){w in w["divisions"] = .array([.object(["name":.string("Premier League"),"country":.string("England"),"clubs":.array([.integer(0),.integer(5)])])]);w["tables"] = .object(["0":rows[0],"5":rows[5]])}
            let result=try LocalPreparedFootballReads.divisions(world:w)
            try t.check(result["divisions"]?.array?.first?["table"]?.array?.count==2,"sparse0,5 table read")
            try t.check(w.state["tables"]?.object?.count==2 && w.state["tables"]?["1"]==nil,"no holes filled in caller")
        }
        try t.test("040 malformed read input fails its exact public-view admission") {
            let bad=try LocalWorldState(state:.object([:]))
            do{_=try LocalPreparedFootballReads.club(world:bad);throw BackendDomainTestFailure(description:"expected malformed world")}
            catch LocalPublicViews.Failure.malformedWorld {try t.check(true,"exact malformed public-world failure")}
            try t.check(bad.state == .object([:]),"failed read does not repair input")
        }
        let aliases:V = .object(["0":.string("Keeper"),"2":.string("Outgoing")]),live=try liveWorld(t,aliases:aliases),state=try LocalPlayerDevelopmentPlanState(world:live,planOrder:[])
        let replacement=[0,1]+Array(3...11),command=LocalLiveMatchCommand.substitution(minute:60,formation:"4-4-2-standard",lineup:replacement,outgoing:2,incoming:1,tactics:nil)
        try t.test("034048 explicit sparse alias assignment becomes natural list") {
            let result=try LocalLiveMatchManagement.update(state:state,engineNameOrder:["0","2"],fixtureIndex:-4,command:command)
            let report=result.state.world.state["calendar"]!["friendly_match_reports"]!.array![0]
            try t.check(result.engineNameOrder==["0","1"],"assignment before outgoing unset")
            try t.check(report["live_management"]?["engine_names"] == .array([.string("Keeper"),.string("Outgoing")]),"actual final order determines list")
            try t.check(report["live_management"]?["bench"] == .array([]) && report["live_management"]?["substitutions_used"] == .integer(1),"one bench use")
            try t.check(report["home_goals"] == .integer(2) && report["away_goals"] == .integer(1),"no resimulation")
            try t.check(report["frames"]==live.state["calendar"]!["friendly_match_reports"]!.array![0]["frames"],"replay frames untouched")
            try t.check(result.state.world.state["calendar"]?["tick"]==live.state["calendar"]?["tick"],"no clock advance")
            try t.check(state.world==live,"live edit input immutable")
        }
        try t.test("034 formation edit retains alias order and newest twenty adjustments") {
            let lineup=[0]+Array(2...11),old=(0..<20).map{minute in V.object(["operation":.string("set-formation"),"minute":.integer(Int64(minute)),"formation":.string("4-4-2-standard"),"lineup":.array(lineup.map{.integer(Int64($0))})])}
            let w=try t.patch(live,["calendar","friendly_match_reports","0","live_management","adjustments"],.array(old))
            let result=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:w,planOrder:[]),engineNameOrder:["0","2"],fixtureIndex:-4,command:.setFormation(minute:61,formation:"4-4-2-standard",lineup:[0]+Array((2...11).reversed()),tactics:nil))
            let management=result.state.world.state["calendar"]!["friendly_match_reports"]!.array![0]["live_management"]!,adjustments=management["adjustments"]!.array!
            try t.check(adjustments.count==20 && adjustments.first?["minute"] == .integer(1) && adjustments.last?["minute"] == .integer(61),"oldest adjustment dropped, new one retained")
            try t.check(management["substitutions_used"] == .integer(0),"formation rearrangement does not consume a substitute")
            try t.check(result.engineNameOrder==["0","2"] && management["engine_names"]==aliases,"formation retains exact aliases and sidecar")
        }
        try t.test("034 substitution limit and goalkeeper role reject before publication") {
            let exhausted=try t.patch(live,["calendar","friendly_match_reports","0","live_management","substitutions_used"],.integer(3))
            try t.expect(LocalLiveMatchManagement.Failure.business("All three substitutions have already been used."),"fourth substitution"){_=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:exhausted,planOrder:[]),engineNameOrder:["0","2"],fixtureIndex:-4,command:command)}
            try t.expect(LocalLiveMatchManagement.Failure.business("P0 is a goalkeeper and can only play in goal."),"goalkeeper outfield"){_=try LocalLiveMatchManagement.update(state:state,engineNameOrder:["0","2"],fixtureIndex:-4,command:.setFormation(minute:10,formation:"4-4-2-standard",lineup:Array(2...11)+[0],tactics:nil))}
            try t.check(state.world==live,"failed live request input remains unpublished")
        }
        try t.test("048 existing incoming retains position and null alias uses player fallback") {
            let existing=try liveWorld(t,aliases:.object(["1":.null,"0":.string("Keeper"),"2":.string("Outgoing")]))
            let result=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:existing,planOrder:[]),engineNameOrder:["1","0","2"],fixtureIndex:-4,command:command)
            try t.check(result.engineNameOrder==["1","0"],"existing incoming position retained")
            try t.check(result.state.world.state["calendar"]!["friendly_match_reports"]!.array![0]["live_management"]?["engine_names"]?.object?["1"] == .string("Outgoing"),"existing incoming overwritten by outgoing")
            let absent=try liveWorld(t,aliases:.null),fallback=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:absent,planOrder:[]),engineNameOrder:[],fixtureIndex:-4,command:command)
            try t.check(fallback.engineNameOrder==["1"],"missing outgoing appends incoming")
            try t.check(fallback.presentation["lineup"]!.array![1]["engine_name"] == .string("P1"),"null alias falls back to player name")
        }
        try t.test("048 adapter negatives preserve genuine array order and exact input shape") {
            try t.expect(LocalLiveMatchManagement.Failure.unsupportedShape,"duplicate alias order"){_=try LocalLiveMatchManagement.update(state:state,engineNameOrder:["0","0"],fixtureIndex:-4,command:command)}
            let list=try liveWorld(t,aliases:.array([.string("A"),.string("B")]))
            try t.expect(LocalLiveMatchManagement.Failure.unsupportedShape,"reversed array order"){_=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:list,planOrder:[]),engineNameOrder:["1","0"],fixtureIndex:-4,command:command)}
            let impossible=try liveWorld(t,aliases:.object(["0":.string("A"),"1":.string("B")]))
            try t.expect(LocalLiveMatchManagement.Failure.unsupportedShape,"natural-order object"){_=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:impossible,planOrder:[]),engineNameOrder:["0","1"],fixtureIndex:-4,command:command)}
            try t.expect(LocalLiveMatchManagement.Failure.invalidRequest,"same-player command"){_=try LocalLiveMatchManagement.update(state:state,engineNameOrder:["0","2"],fixtureIndex:-4,command:.substitution(minute:60,formation:"4-4-2-standard",lineup:[0]+Array(2...11),outgoing:2,incoming:2,tactics:nil))}
        }
        try t.test("048 lexical numeric keys and noncanonical string keys do not become lists") {
            let order=["0","1","10","2","3","4","5","6","7","8","9"],map=V.object(Dictionary(uniqueKeysWithValues:order.map{($0,V.string($0))}))
            let changed=try LocalLiveMatchManagementSupport.changedAliases(map,order:order,outgoing:999,incoming:10)
            try t.check(changed.order==order && changed.value.object != nil,"lexical0..10 is not natural list order")
            let text=try LocalLiveMatchManagementSupport.changedAliases(.object(["00":.string("literal"),"0":.string("numeric")]),order:["00","0"],outgoing:2,incoming:1)
            try t.check(text.order==["00","0","1"] && text.value["00"] == .string("literal"),"noncanonical00 remains distinct")
            let same=try LocalLiveMatchManagementSupport.changedAliases(aliases,order:["0","2"],outgoing:2,incoming:2)
            try t.check(same.order==["0"] && same.value == .array([.string("Keeper")]),"helper same-key assign then unset preserved")
        }
    }
}
