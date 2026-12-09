import Foundation

/// Genuine producer-to-consumer native composition, not PHP comparison or installed career migration.
@main struct IndexedTableCompositionTests {
    typealias V=LocalJSONValue
    static var checks=0
    enum TestFailure:Error{case failed(String)}
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func check(_ value:@autoclosure ()throws->Bool,_ label:String)throws{guard try value() else{throw TestFailure.failed(label)};checks+=1}
    static func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState{var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))}
    static func living(_ w:inout [String:V],_ body:(inout [String:V])->Void){var l=w["living"]!.object!;body(&l);w["living"] = .object(l)}
    static func failConsumers(_ w:LocalWorldState,_ countries:LocalCountryCatalogue)throws {
        let original=w
        do{_=try LocalAIManagerAssessment.assess(world:w,catalogue:countries,date:"2026-12-01");throw TestFailure.failed("AI accepted malformed tables")}
        catch LocalAIManagerAssessment.Failure.unsupportedWorldShape{checks+=1}
        do{_=try LocalHumanBoardAssessment.assessAfterMatch(world:w,catalogue:countries);throw TestFailure.failed("human accepted malformed tables")}
        catch LocalHumanBoardAssessment.Failure.unsupportedShape{checks+=1}
        try check(w == original,"failure leaves caller complete world unchanged")
    }
    static func selected(_ row:V)->LocalMatchSelection{LocalMatchSelection(starting:row["starting"]!.array!.map{Int($0.integer!)},bench:row["bench"]!.array!.map{Int($0.integer!)},formation:row["formation"]!.string!,mentality:row["mentality"]!.string!,tactics:row["tactics"]!.object!.mapValues{$0.string!})}
    static func main()throws {
        setbuf(stdout,nil)
        let args=CommandLine.arguments,countries=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        let generated=try LocalWorldFactory(bundle:GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))).create(baseSeed:161803)
        var initialization=LocalLivingCareer(world:generated,catalogue:countries);try initialization.ensure();let normalized=try initialization.snapshot()
        let denseAI=try LocalAIManagerAssessment.assess(world:normalized,catalogue:countries,date:"no matches")
        let denseHuman=try LocalHumanBoardAssessment.assessAfterMatch(world:normalized,catalogue:countries)
        try check(denseAI.state["tables"] == normalized.state["tables"] && denseHuman.world.state["tables"] == normalized.state["tables"],"normal176-club80-table dense input retained")
        let canonicalMap=try edit(normalized){$0["tables"] = .object(Dictionary(uniqueKeysWithValues:$0["tables"]!.array!.enumerated().map{(String($0.offset),$0.element)}))}
        let mapAI=try LocalAIManagerAssessment.assess(world:canonicalMap,catalogue:countries,date:"no matches"),mapHuman=try LocalHumanBoardAssessment.assessAfterMatch(world:canonicalMap,catalogue:countries)
        try check(mapAI.state["living"] == denseAI.state["living"] && mapHuman.world.state["living"] == denseHuman.world.state["living"],"equivalent dense/map input variants produce same consumer effects")
        try check(mapAI.state["tables"] == canonicalMap.state["tables"] && mapHuman.world.state["tables"] == canonicalMap.state["tables"],"canonical map container never densified")
        // Labelled pre-movement input restricts the real shrinking pool to an existing key beyond a gap.
        let input=try edit(normalized){w in
            var clubs=w["clubs"]!.array!
            for i in clubs.indices{var c=clubs[i].object!;if c["division"] == .string("English non-league"){c["division"] = .string("European non-league")};if i==175{c["division"] = .string("English non-league");c["country"] = .string("England")};clubs[i] = .object(c)};w["clubs"] = .array(clubs)
            var rows=w["tables"]!.array!
            for(key,rank,points)in [(0,3,23),(1,1,50),(2,2,40)]{var row=rows[key].object!;row["rank"]=n(rank);row["played"]=n(8);row["points"]=n(points);rows[key] = .object(row)};w["tables"] = .array(rows)
            var fixtures=w["fixtures"]!.array!
            fixtures.append(.object(["date":.string("2026-12-01"),"competition":.string("Premier League"),"round":n(1),"home_club_key":n(0),"away_club_key":n(1),"home_goals":n(2),"away_goals":n(0),"is_final":.bool(false)]));w["active_fixture_index"]=n(fixtures.count-1);w["fixtures"] = .array(fixtures)
            living(&w){l in var b=l["board"]!.object!;b.removeValue(forKey:"appointment_matches_played");l["board"] = .object(b)
                var ai=l["ai_managers"]!.array!,m=ai.firstIndex{$0["club_name"] == clubs[1]["name"]}!,manager=ai[m].object!;manager["confidence"]=n(60);manager["assessments"]=n(0);ai[m] = .object(manager);l["ai_managers"] = .array(ai)
                var narrative=l["narrative"]!.object!;narrative["current"] = .object(["context":.object([:])]);l["narrative"] = .object(narrative)
            }
        }
        let inputBefore=input,produced=try LocalSeasonMovement.apply(world:input),tables=produced.state["tables"]!
        try check(input == inputBefore,"movement caller input immutable")
        try check(produced.state["national_exchange"]?["promoted"] == n(175),"actual source movement selected real sole eligible key175")
        try check(tables.object != nil && tables["175"]?["club_key"] == n(175) && tables["175"]?["rank"] == nil,"actual producer sparse zero row with no fabricated rank")
        try check(tables["80"] == nil && tables["174"] == nil,"actual sparse gaps remain absent")
        let tableBytes=try tables.encoded()
        let required=Set(produced.state["divisions"]!.array!.flatMap{$0["clubs"]!.array!.map{Int($0.integer!)}}).union([0])
        try check(required.contains(175) && !required.contains(80) && LocalLivingCareer.admitsIndexedTables(tables,requiredClubKeys:required),"key-set admission accepts map count81 with required175 and absent unrelated80")
        var livingConsumer=LocalLivingCareer(world:produced,catalogue:countries);try livingConsumer.ensure();let ensured=try livingConsumer.snapshot()
        try check(livingConsumer.table(0)["points"] == n(23) && livingConsumer.table(175)["points"] == n(0),"existing exact accessor reads actual sparse values")
        try check(livingConsumer.table(80).isEmpty && livingConsumer.table(Int.max).isEmpty && livingConsumer.table(-1).isEmpty,"safe missing/out-of-range accessor defaults")
        try check(ensured.state["living"]?["board"]?["appointment_matches_played"] == n(8),"real ensure reads played8 rather than silently missing map")
        try check(ensured.state["living"]?["narrative"]?["current"]?["context"]?["detail"] == .string("3rd place with 22 league matches remaining."),"inherited narrative table context uses actual sparse rows")
        let ensuredBytes=try ensured.state["tables"]!.encoded()
        try check(ensured.state["tables"] == tables && ensuredBytes == tableBytes,"ensure preserves exact table bytes")
        let ai=try LocalAIManagerAssessment.assess(world:produced,catalogue:countries,date:"2026-12-01")
        let aiRow=ai.state["living"]!["ai_managers"]!.array!.first{$0["club_name"] == produced.state["clubs"]!.array![1]["name"]}!
        try check(aiRow["assessments"] == n(1) && (aiRow["confidence"]!.integer!)<60,"public AI performs actual loss assessment on sparse map")
        try check(ai.state["tables"] == tables,"AI does not rewrite tables")
        let human=try LocalHumanBoardAssessment.assessAfterMatch(world:produced,catalogue:countries)
        try check(human.world.state["living"]?["board"]?["league_position"] == n(3) && human.world.state["living"]?["board"]?["appointment_matches_played"] == n(9),"public human observes actual rank and appointment8+1")
        try check(human.world.state["tables"] == tables,"human preserves table container/value")
        let narrative=try LocalMatchNarrative.recordMatch(world:produced,clubKey:0,narrative:.object([:]),boardConfidence:65,boardChange:0)
        try check(narrative["current"]?["context"]?["detail"] == .string("3rd place with 22 league matches remaining."),"already-supported public narrative sparse context")
        // Actual preparation for public projection requirements, not synthetic initialized metadata.
        let cups=try LocalDomesticCupRuntime.ensureInitialDraws(world:produced)
        let ordered=["European Cup","Cup Winners' Cup","UEFA Cup"]
        let publicWorld=try LocalEuropeanCompetitionRuntime.initialize(state:LocalEuropeanCompetitionState(world:cups,competitionOrder:ordered)).world
        try check(publicWorld.state["tables"] == tables,"real competition preparation preserves sparse tables")
        let football=try LocalPublicViews.football(world:publicWorld,catalogue:countries),livingView=try LocalPublicViews.living(world:publicWorld,catalogue:countries)
        let promotedName=produced.state["clubs"]!.array![175]["name"]!,leagueTwo=football["divisions"]!["divisions"]!.array!.first{$0["name"] == .string("League Two")}!,publicPromoted=leagueTwo["table"]!.array!.first{$0["club_name"] == promotedName}
        try check(publicPromoted != nil && publicPromoted?["points"] == n(0) && publicPromoted?["rank"] == nil,"public division projection shows actual promoted club/zero stats without invented rank")
        try check(livingView["board"]?["appointment_matches_played"] == n(8),"public Living projection real ensure reads sparse played value")
        let publicBytes=try publicWorld.state["tables"]!.encoded()
        try check(publicBytes == tableBytes,"all public projections read-only on source world")
        let fields=try LocalEuropeanCompetitionRuntime.qualificationFields(world:publicWorld)
        try check(fields["European Cup"]?.isEmpty == false,"existing European indexed ranking consumes sparse tables")
        // Genuine local selection+kernel result, consumed by existing public record/rank helper.
        var recordInput=publicWorld
        let home=try selected(LocalSeasonSelection.selection(world:&recordInput,clubKey:0)),away=try selected(LocalSeasonSelection.selection(world:&recordInput,clubKey:1))
        let result=try LocalCompatibilityMatch.play(world:recordInput,homeClubKey:0,awayClubKey:1,home:home,away:away,seed:12345)
        let fixtureIndex=Int(produced.state["active_fixture_index"]!.integer!)
        let recorded=try LocalCompetitiveRecord.record(world:recordInput,fixtureIndex:fixtureIndex,result:result)
        try check(recorded.state["tables"]?.object != nil && recorded.state["tables"]?["80"] == nil && recorded.state["tables"]?["175"]?["rank"]?.integer != nil,"actual record/rank keeps sparse shape and ranks current membership")
        try check(recorded.state["tables"]?["0"]?["played"] == n(9) && recorded.state["tables"]?["63"] == tables["63"],"actual record updates involved row and retains unranked relegated row")
        try check(recordInput.state["tables"] == tables,"record caller unchanged")
        for bad:V? in [nil,.null,.integer(0)]{
            try failConsumers(edit(produced){w in var map=tables.object!;map["175"]=bad;w["tables"] = .object(map)},countries)
        }
        for key in ["01","+1","1.0","-0"]{try failConsumers(edit(produced){w in var map=tables.object!;map[key] = .object([:]);w["tables"] = .object(map)},countries)}
        try failConsumers(edit(produced){$0["tables"] = .bool(false)},countries)
        for replacement:V? in [nil,.null] {
            let absent=try edit(produced){$0["tables"]=replacement}
            let noAI=try LocalAIManagerAssessment.assess(world:absent,catalogue:countries,date:"no matches"),noHuman=try LocalHumanBoardAssessment.assessAfterMatch(world:absent,catalogue:countries)
            try check(noAI.state["tables"] == replacement && noHuman.world.state["tables"] == replacement,"preserve prior absent/null whole-table admission without insertion")
        }
        let signed=try edit(produced){w in var map=tables.object!;map["-1"] = .object(["points":n(99)]);w["tables"] = .object(map)}
        try check(LocalLivingCareer.admitsIndexedTables(signed.state["tables"]!,requiredClubKeys:required),"canonical signed extra retained keys supported")
        let signedConsumer=LocalLivingCareer(world:signed,catalogue:countries)
        try check(signedConsumer.table(-1)["points"] == n(99),"exact signed-key lookup without alias")
        let finalBytes=try tables.encoded()
        try check(produced.state["tables"] == tables && finalBytes == tableBytes,"original producer result never padded/rekeyed/rewritten")
        print("PASS \(checks) native sparse-table composition checks; PHP parity PENDING explicit user approval")
    }
}
