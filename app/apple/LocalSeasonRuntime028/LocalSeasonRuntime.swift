import Foundation

/// Complete SeasonEngine completion/rollover value closure. No Living annual lifecycle or persistence.
public enum LocalSeasonRuntime {
    public enum Failure:Error,Equatable {
        case seasonNotComplete,unsupportedShape,unsupportedDate,arithmeticOverflow
        public var message:String{self == .seasonNotComplete ? "The season must be completed before rollover.":"Unsupported season runtime input."}
    }
    private typealias V=LocalJSONValue
    private typealias S=LocalSeasonSupport028
    private static func change(_ world:inout LocalWorldState,_ body:(inout [String:V])throws->Void)throws{var w=world.state.object!;try body(&w);world=try S.world(w)}
    private static func european(_ world:LocalWorldState,_ order:[String])throws->LocalEuropeanCompetitionState{try LocalEuropeanCompetitionState(world:world,competitionOrder:order)}
    public struct Result { public let state:LocalEuropeanCompetitionState; public let cupOrder:[String] }
    /// Canonical-reopened input adapter. Explicit-order callers use the overload below.
    public static func complete(state input:LocalEuropeanCompetitionState)throws->LocalEuropeanCompetitionState {
        try complete(state:input,cupOrder:LocalDomesticCupState.canonicalInput(world:input.world).cupOrder).state
    }
    public static func complete(state input:LocalEuropeanCompetitionState,cupOrder:[String])throws->Result {
        _ = try LocalDomesticCupState(world:input.world,cupOrder:cupOrder)
        if input.world.state["calendar"]?["stage"] == .string("season-complete-v2"){return Result(state:input,cupOrder:cupOrder)}
        try S.bounds(input.world.state)
        var world=input.world,order=input.competitionOrder,cups=cupOrder
        try change(&world){w in if w["match_reports"] == nil || w["match_reports"] == .null{w["match_reports"] = .array([])};if w["season_statistics"] == nil || w["season_statistics"] == .null{w["season_statistics"] = .object(["clubs":.array([]),"players":.array([])])}}
        let domestic=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:world,cupOrder:cups));world=domestic.world;cups=domestic.cupOrder
        let initialized=try LocalEuropeanCompetitionRuntime.initialize(state:european(world,order));world=initialized.world;order=initialized.competitionOrder
        // PHP foreach snapshots the candidate array. Appended fixtures are reached in later traversals only.
        let first=try S.list(world.state["fixtures"])
        for(i,f)in first.enumerated(){guard let goals=f["home_goals"] else{throw Failure.unsupportedShape};if goals != .null{continue};try play(&world,index:i,fixture:f,stream:"league-\(i)",knockout:S.truth(f["knockout"]),active:true,context:nil,penaltyOverride:false)}
        var tables=world.state["tables"] ?? .array([])
        try LocalCompetitiveRecordSupport.rank(&tables,divisions:S.list(world.state["divisions"]))
        try change(&world){$0["tables"]=tables}
        for division in try S.list(world.state["divisions"]){let ordered=try S.ordered(S.keys(division["clubs"]),tables:world.state["tables"]);guard let winner=ordered.first,let name=division["name"]?.string else{throw Failure.unsupportedShape};world=try LocalClubSeasonRecords.recordLeagueWinner(world:world,division:name,clubKey:winner)}
        while try pending(world.state["cups"]) {
            let domestic=try LocalDomesticCupRuntime.advanceCompletedRounds(state:LocalDomesticCupState(world:world,cupOrder:cups));world=domestic.world;cups=domestic.cupOrder
            let snapshot=try S.list(world.state["fixtures"])
            for(i,f)in snapshot.enumerated(){guard let goals=f["home_goals"] else{throw Failure.unsupportedShape};if goals != .null || !S.truth(f["knockout"]){continue};guard let name=f["competition"]?.string else{throw Failure.unsupportedShape};let round=try S.int(f["round"]);try play(&world,index:i,fixture:f,stream:"\(name)-\(round)-\(i)",knockout:true,active:true,context:nil,penaltyOverride:true)}
        }
        while try pending(world.state["european_competitions"]) {
            let advanced=try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:european(world,order));world=advanced.world;order=advanced.competitionOrder
            let snapshot=try S.list(world.state["fixtures"])
            for(i,f)in snapshot.enumerated(){guard let goals=f["home_goals"] else{throw Failure.unsupportedShape};if goals != .null || !LocalEuropeanCompetitionRuntime.isEuropeanFixture(fixture:f){continue};let context=try LocalEuropeanCompetitionRuntime.decidingLegContext(world:world,fixture:f);try play(&world,index:i,fixture:f,stream:"europe-\(i)",knockout:S.truth(f["knockout"]),active:false,context:context,penaltyOverride:false)}
        }
        let names=["Championship","League One","League Two"],divisions=try S.list(world.state["divisions"])
        for(i,name)in names.enumerated(){guard divisions.indices.contains(i+1) else{throw Failure.unsupportedShape};let keys=try byRank(S.keys(divisions[i+1]["clubs"]),world:world);let winner=try tournament(world,Array(keys.dropFirst(2).prefix(4)),"Play-off \(name)");try change(&world){w in var playoffs=try S.fields(w["playoffs"]);playoffs[name]=S.n(winner);w["playoffs"] = .object(playoffs)}}
        guard divisions.indices.contains(3) else{throw Failure.unsupportedShape}
        let lastDivision=try byRank(S.keys(divisions[3]["clubs"]),world:world);guard let relegated=lastDivision.last else{throw Failure.unsupportedShape}
        let clubs=try S.list(world.state["clubs"]),pool=clubs.filter{$0["division"] == .string("English non-league")}
        guard !pool.isEmpty else{throw Failure.unsupportedShape}
        let base=try S.int(world.state["base_seed"]),season=try S.int(world.state["calendar"]?["season"])
        var random=SeededRandom.named(baseSeed:Int64(base),stream:"season-\(season)-national-promotions")
        let promoted=try S.int(pool[Int(try random.between(0,Int64(pool.count-1)))]["club_key"])
        try change(&world){$0["national_exchange"] = .object(["promoted":S.n(promoted),"relegated":S.n(relegated)])}
        world=try LocalSeasonMovement.prepareSuperLeagueExchange(world:world)
        world=try LocalClubSeasonRecords.recordSeason(world:world)
        try change(&world){w in var calendar=try S.fields(w["calendar"]);calendar["tick"]=S.n(50);calendar["week"]=S.n(52);calendar["stage"] = .string("season-complete-v2");w["calendar"] = .object(calendar)}
        return try Result(state:european(world,order),cupOrder:cups)
    }
    private static func pending(_ value:V?)throws->Bool {
        let rows:[V]
        if let o=value?.object{rows=Array(o.values)}else if let a=value?.array{rows=a}else{throw Failure.unsupportedShape}
        for row in rows{guard row.object != nil else{throw Failure.unsupportedShape};if row["winner"] == nil || row["winner"] == .null{return true}}
        return false
    }
    private static func selection(_ value:V)throws->LocalMatchSelection {
        let row=try S.fields(value),tactics=try S.fields(row["tactics"])
        guard let formation=row["formation"]?.string,let mentality=row["mentality"]?.string,tactics.values.allSatisfy({$0.string != nil}) else{throw Failure.unsupportedShape}
        return LocalMatchSelection(starting:try S.keys(row["starting"]),bench:try S.keys(row["bench"]),formation:formation,mentality:mentality,tactics:tactics.mapValues{$0.string!})
    }
    private static func match(_ world:inout LocalWorldState,_ home:Int,_ away:Int,_ stream:String,_ knockout:Bool,_ context:LocalTwoLegContext?)throws->V {
        let homeSelection=try selection(LocalSeasonSelection.selection(world:&world,clubKey:home)),awaySelection=try selection(LocalSeasonSelection.selection(world:&world,clubKey:away))
        let seed=SeededRandom.named(baseSeed:Int64(try S.int(world.state["base_seed"])),stream:stream).state
        return try LocalCompatibilityMatch.play(world:world,homeClubKey:home,awayClubKey:away,home:homeSelection,away:awaySelection,seed:Int64(seed),knockout:knockout,twoLegContext:context)
    }
    private static func winner(_ f:V,_ result:V)throws->V {
        if !S.truth(f["knockout"]){return .null}
        let home=try S.int(f["home_club_key"]),away=try S.int(f["away_club_key"]),hg=try S.int(result["home_goals"]),ag=try S.int(result["away_goals"])
        return S.n(hg>ag ? home:ag>hg ? away:result["penalties"]?["winner"] == .string("home") ? home:away)
    }
    private static func play(_ world:inout LocalWorldState,index:Int,fixture:V,stream:String,knockout:Bool,active:Bool,context:LocalTwoLegContext?,penaltyOverride:Bool)throws {
        let home=try S.int(fixture["home_club_key"]),away=try S.int(fixture["away_club_key"])
        if active{try change(&world){$0["active_fixture_index"]=S.n(index)}}
        let result=try match(&world,home,away,stream,knockout,context)
        var winning=try winner(fixture,result)
        if penaltyOverride,let penalties=result["penalties"],penalties != .null{winning=S.n(penalties["winner"] == .string("home") ? home:away)}
        try change(&world){w in var fixtures=try S.list(w["fixtures"]);guard fixtures.indices.contains(index) else{throw Failure.unsupportedShape};var row=try S.fields(fixtures[index]);row["home_goals"]=result["home_goals"];row["away_goals"]=result["away_goals"];row["winner_club_key"]=winning;fixtures[index] = .object(row);w["fixtures"] = .array(fixtures)}
        world=try LocalCompetitiveRecord.record(world:world,fixtureIndex:index,result:result,rankTables:false)
        if active{try change(&world){$0.removeValue(forKey:"active_fixture_index")}}
    }
    private static func byRank(_ keys:[Int],world:LocalWorldState)throws->[Int]{
        var ranks:[Int:Int]=[:];for key in keys{ranks[key]=try S.int(S.at(world.state["tables"],key)?["rank"])}
        return keys.enumerated().sorted{a,b in ranks[a.element] == ranks[b.element] ? a.offset<b.offset:ranks[a.element]!<ranks[b.element]!}.map{$0.element}
    }
    private static func tournament(_ input:LocalWorldState,_ participants:[Int],_ name:String)throws->Int {
        var world=input,remaining=participants,round=1
        guard !remaining.isEmpty else{throw Failure.unsupportedShape}
        while remaining.count>1 {
            var next:[Int]=[],i=0
            while i<remaining.count {
                if i+1>=remaining.count{next.append(remaining[i]);i=try S.add(i,2);continue}
                let home=remaining[i],away=remaining[i+1],result=try match(&world,home,away,"\(name)-\(round)-\(i)",true,nil),hg=try S.int(result["home_goals"]),ag=try S.int(result["away_goals"])
                next.append(hg>ag || hg==ag && result["penalties"]?["winner"] == .string("home") ? home:away);i=try S.add(i,2)
            }
            remaining=next;round=try S.add(round,1)
        }
        return remaining[0]
    }
    /// Canonical-reopened input adapter; sorting happens before any refresh appends cups.
    public static func rollover(state input:LocalEuropeanCompetitionState)throws->LocalEuropeanCompetitionState {
        try rollover(state:input,cupOrder:LocalDomesticCupState.canonicalInput(world:input.world).cupOrder).state
    }
    public static func rollover(state input:LocalEuropeanCompetitionState,cupOrder:[String])throws->Result {
        _ = try LocalDomesticCupState(world:input.world,cupOrder:cupOrder)
        var cups=cupOrder
        guard ["season-complete-v2","close-season"].contains(input.world.state["calendar"]?["stage"]?.string ?? "") else{throw Failure.seasonNotComplete}
        try S.bounds(input.world.state)
        var world=try LocalSeasonMovement.apply(world:input.world)
        let qualified=try LocalEuropeanCompetitionRuntime.prepareNextSeason(state:european(world,input.competitionOrder));world=qualified.world
        let season=try S.add(S.int(world.state["calendar"]?["season"]),1),divisions=try S.list(world.state["divisions"])
        var fixtures:[V]=[]
        for d in divisions{guard let name=d["name"]?.string else{throw Failure.unsupportedShape};fixtures += try leagueFixtures(name,keys:S.keys(d["clubs"]),season:season)}
        try change(&world){w in w["fixtures"] = .array(fixtures);w["tables"]=try resetTables(w["tables"])}
        let refreshed=try LocalDomesticCupRuntime.refreshEntryRounds(state:LocalDomesticCupState(world:world,cupOrder:cups));world=refreshed.world;cups=refreshed.cupOrder
        try change(&world){w in
            guard var cups=w["cups"]?.object else{throw Failure.unsupportedShape}
            for key in cups.keys{var cup=try S.fields(cups[key]);cup["winner"] = .null;for f in ["current_round","fixture_indexes","byes","rounds"]{cup.removeValue(forKey:f)};cups[key] = .object(cup)}
            w["cups"] = .object(cups);w.removeValue(forKey:"european_competitions");w["match_reports"] = .array([]);w["season_statistics"] = .object(["clubs":.array([]),"players":.array([])])
            let opponents=try friendlies(w,season)
            var calendar=try S.fields(w["calendar"]);calendar["season"]=S.n(season);calendar["week"]=S.n(1);calendar["stage"] = .string("preseason-weeks");calendar["tick"]=S.n(try S.add(S.int(calendar["tick"]),1));calendar["friendly_club_key"]=w["human_club_key"];calendar["friendly_opponents"] = .array(opponents.map(S.n));calendar["friendly_results"] = .array([]);calendar["friendly_match_reports"] = .array([]);calendar["close_season_week"]=S.n(0);w["calendar"] = .object(calendar)
            let base=try S.int(w["base_seed"]);var players=try S.list(w["players"])
            for i in players.indices{var p=try S.fields(players[i]);let key=try S.int(p["player_key"]);var random=SeededRandom.named(baseSeed:Int64(base),stream:"season-\(season)-return-player-\(key)");p["fitness"] = .integer(try random.between(45,235));p["confidence"] = .integer(try random.between(85,180));p["skill"] = .string(LocalWorldPlayers.skill(LocalMatchSkills.observedRating(try S.int(p["ability"]),assessmentSeed:try S.int(p["assessment_seed"]),skillIndex:0,form:try S.int(p["form"]),confidence:try S.int(p["confidence"]))));players[i] = .object(p)};w["players"] = .array(players)
        }
        let domestic=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:world,cupOrder:cups));world=domestic.world;cups=domestic.cupOrder
        // Source removed the map, so its prior traversal order is no longer applicable.
        return try Result(state:LocalEuropeanCompetitionRuntime.initialize(state:european(world,[])),cupOrder:cups)
    }
    private static func resetTables(_ input:V?)throws->V {
        func reset(_ value:V)throws->V{let row=try S.fields(value);guard let key=row["club_key"] else{throw Failure.unsupportedShape};var zero=Dictionary(uniqueKeysWithValues:["played","won","drawn","lost","goals_for","goals_against","points"].map{($0,S.n(0))});zero["club_key"]=key;return .object(zero)}
        if let a=input?.array{return .array(try a.map(reset))}
        if let o=input?.object{var output:[String:V]=[:];for(k,v)in o{guard let i=Int(k),String(i)==k else{throw Failure.unsupportedShape};output[k]=try reset(v)};return .object(output)}
        throw Failure.unsupportedShape
    }
    private static func friendlies(_ w:[String:V],_ season:Int)throws->[Int] {
        let human=try S.int(w["human_club_key"]),clubs=try S.list(w["clubs"]),base=try S.int(w["base_seed"])
        var pool=clubs.indices.filter{$0 != human},random=SeededRandom.named(baseSeed:Int64(base),stream:"friendlies-season-\(season)"),opponents:[Int]=[]
        while opponents.count<4 && !pool.isEmpty{opponents.append(pool.remove(at:Int(try random.between(0,Int64(pool.count-1)))))};return opponents
    }
    private static func leagueFixtures(_ name:String,keys:[Int],season:Int)throws->[V] {
        let year=try S.add(2025,season);guard (1900...9999).contains(year) else{throw Failure.unsupportedDate}
        var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(secondsFromGMT:0)!
        guard let start=calendar.date(from:DateComponents(year:year,month:8,day:8)) else{throw Failure.unsupportedDate}
        func date(_ weeks:Int)throws->String{let days=try S.mul(weeks,7);guard let day=calendar.date(byAdding:.day,value:days,to:start) else{throw Failure.unsupportedDate};let c=calendar.dateComponents([.year,.month,.day],from:day);guard let y=c.year,let m=c.month,let d=c.day,(1900...9999).contains(y) else{throw Failure.unsupportedDate};return String(format:"%04d-%02d-%02d",y,m,d)}
        var rotation=keys,rounds:[V]=[]
        let count=max(0,try S.sub(rotation.count,1))
        for round in 0..<count {
            let pairs=try S.add(rotation.count,1)/2
            for match in 0..<pairs{var left=rotation[match],right=rotation[rotation.count-1-match];if (round+match)%2==1{swap(&left,&right)};rounds.append(.object(["competition":.string(name),"round":S.n(try S.add(round,1)),"date":.string(try date(round)),"home_club_key":S.n(left),"away_club_key":S.n(right),"home_goals":.null,"away_goals":.null]))}
            rotation=[rotation[0],rotation[rotation.count-1]]+Array(rotation.dropFirst().dropLast())
        }
        var fixtures:[V]=[]
        for f in rounds{fixtures.append(f);var back=f.object!;back["round"]=S.n(try S.add(S.int(f["round"]),count));back["date"] = .string(try date(S.add(S.int(f["round"])-1,count)));back["home_club_key"]=f["away_club_key"];back["away_club_key"]=f["home_club_key"];fixtures.append(.object(back))}
        return fixtures
    }
}
