import Foundation

@main struct SeasonMovementTests {
    typealias V=LocalJSONValue
    typealias API=LocalSeasonMovement
    static var checks=0
    static let names=["Premier League","Championship","League One","League Two","Euro Super League"]
    enum TestFailure:Error{case failed(String)}
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func check(_ condition:@autoclosure () throws->Bool,_ label:String)throws{guard try condition() else{throw TestFailure.failed(label)};checks+=1}
    static func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState{var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))}
    static func club(_ w:inout [String:V],_ key:Int,_ body:(inout [String:V])->Void){var cs=w["clubs"]!.array!,c=cs[key].object!;body(&c);cs[key] = .object(c);w["clubs"] = .array(cs)}
    static func table(_ w:inout [String:V],_ key:Int,_ body:(inout [String:V])->Void){var ts=w["tables"]!.array!,t=ts[key].object!;body(&t);ts[key] = .object(t);w["tables"] = .array(ts)}
    static func fixture(_ home:Int,_ away:Int,competition:String="European Cup",final:V = .bool(true),played:Bool=false)->V{.object(["home_club_key":n(home),"away_club_key":n(away),"competition":.string(competition),"is_final":final,"home_goals":played ? n(1):.null,"away_goals":played ? n(0):.null])}
    static func base()throws->LocalWorldState{
        let cs=(0..<34).map{key->V in .object(["club_key":n(key),"name":.string(String(format:"Club %02d",key)),"division":.string(key<30 ? names[key/6]:"English non-league"),"country":.string(key<24 || key>=30 || key%2==0 ? "England":"France")])}
        let ds=names.enumerated().map{i,name in V.object(["name":.string(name),"clubs":.array((i*6..<i*6+6).map(n)),"unrelated":n(i)])}
        let ts=(0..<30).map{V.object(["club_key":n($0),"points":n(100-$0),"goals_for":n(30),"goals_against":n(10),"rank":n(99),"unrelated":.string("retained")])}
        return try LocalWorldState(state:.object(["base_seed":n(314159),"clubs":.array(cs),"divisions":.array(ds),"tables":.array(ts),"fixtures":.array([]),"calendar":.object(["season":n(3),"week":n(52),"tick":n(99),"stage":.string("unit component input")]),"players":.array([.object(["sentinel":n(1)])]),"economy":.object(["cash_minor_units":n(123)]),"playoffs":.object([:]),"national_exchange":.object(["promoted":n(999)]),"unknown":.string("preserved")]))
    }
    static func members(_ w:LocalWorldState,_ name:String)->[V]{w.state["divisions"]!.array!.first{$0["name"] == .string(name)}!["clubs"]!.array!}
    static func run(_ input:LocalWorldState,prepare:Bool=false)throws->LocalWorldState{
        let original=input,result=try prepare ? API.prepareSuperLeagueExchange(world:input):API.apply(world:input)
        try check(input == original,"caller value immutable")
        for key in ["players","economy","calendar","unknown"]{try check(input.state[key] == result.state[key],"unreached \(key) unchanged")}
        if prepare{try check(input.state["clubs"] == result.state["clubs"] && input.state["divisions"] == result.state["divisions"] && input.state["tables"] == result.state["tables"],"prepare membership/table purity")}
        return result
    }
    static func failure(_ expected:API.Failure,_ input:LocalWorldState,prepare:Bool=false)throws{
        let original=input
        do{_=try run(input,prepare:prepare)}catch let actual as API.Failure{try check(actual == expected,"exact typed failure \(expected)");try check(input == original,"failed value has no partial mutation");return};throw TestFailure.failed("expected \(expected)")
    }
    static func main()throws{
        setbuf(stdout,nil)
        let w=try base(),prepared=try run(w,prepare:true)
        try check(prepared.state["super_league_exchange"]?["promoted"]?.array == [] && prepared.state["super_league_exchange"]?["relegated"]?.array == [],"zero promotion must not slice -0")
        let minimal=try LocalWorldState(state:.object(["divisions":.array([.object(["name":.string("Euro Super League"),"clubs":.array([n(0)])])]),"fixtures":.array([]),"tables":.array([.object(["points":n(0),"goals_for":n(0),"goals_against":n(0)])])]))
        try check(try API.prepareSuperLeagueExchange(world:minimal).state["super_league_exchange"]?["promoted"]?.array == [],"prepare does not require unused domestic divisions/clubs")
        let existing=try run(edit(w){$0["fixtures"] = .array([fixture(24,25)])},prepare:true)
        try check(existing.state["super_league_exchange"]?["finalists"]?.array == [n(24),n(25)] && existing.state["super_league_exchange"]?["promoted"]?.array == [],"existing Super finalists not promoted again")
        let finals=try edit(w){$0["fixtures"] = .array([fixture(0,24,final:n(1)),fixture(6,0,competition:"Cup Winners' Cup",final:.string("1")),fixture(12,6,competition:"UEFA Cup"),fixture(18,19,competition:"FA Cup"),fixture(20,21,final:.string("0"))])}
        let exchanged=try run(finals,prepare:true),e=exchanged.state["super_league_exchange"]!
        try check(e["finalists"]?.array == [n(0),n(24),n(6),n(12)],"truthy unplayed European finalists first-seen order/uniqueness")
        try check(e["promoted"]?.array == [n(0),n(6),n(12)] && e["relegated"]?.array == [n(27),n(28),n(29)],"all three tournament finalist promotions and actual bottom keys")
        try check(e["english_promoted"] == n(3) && e["english_relegated"] == n(1),"strict England counts")
        let countryCase=try run(edit(finals){club(&$0,0){$0["country"] = .string("england")}},prepare:true)
        try check(countryCase.state["super_league_exchange"]?["english_promoted"] == n(2),"no inferred/normalized country")
        let ranked=try edit(finals){w in
            for k in 24..<30{table(&w,k){$0["points"]=n(10);$0["goals_for"]=n(10);$0["goals_against"]=n(10);$0["rank"]=n(30-k)}}
            table(&w,24){$0["points"]=n(12)};table(&w,25){$0["points"]=n(11)};table(&w,26){$0["goals_for"]=n(12);$0["goals_against"]=n(11)};table(&w,27){$0["goals_against"]=n(9)};table(&w,28){$0["goals_for"]=n(11);$0["goals_against"]=n(11)}
        }
        try check(try run(ranked,prepare:true).state["super_league_exchange"]?["relegated"]?.array == [n(27),n(28),n(29)],"points/GD/GF ranking ignores stale ranks")
        let allTied=try edit(finals){w in for k in 24..<30{table(&w,k){$0["points"]=n(0);$0["goals_for"]=n(0);$0["goals_against"]=n(0)}}}
        try check(try run(allTied,prepare:true).state["super_league_exchange"]?["relegated"]?.array == [n(27),n(28),n(29)],"club-key ascending final tiebreak")
        let automatic=try run(finals),explicit=try run(exchanged)
        try check(automatic == explicit,"missing exchange performs actual prepare before apply")
        let nullExchange=try run(edit(finals){$0["super_league_exchange"] = .null})
        try check(nullExchange == automatic,"null exchange has isset-missing behavior")
        let authoritative=try run(edit(finals){$0["super_league_exchange"] = .object([:])})
        try check(members(authoritative,"Euro Super League") == members(w,"Euro Super League"),"nonnull empty exchange is authoritative despite current finalists")
        try check(authoritative.state["super_league_exchange"] == .object([:]),"no cache recomputation")
        let ordinary=try run(prepared)
        try check(members(ordinary,"Premier League") == [n(0),n(1),n(2),n(6),n(7),n(8)],"normal top division movement merge order")
        let playoff=try run(edit(prepared){$0["playoffs"] = .object(["Championship":n(11)])})
        try check(members(playoff,"Premier League") == [n(0),n(1),n(2),n(6),n(7),n(11)],"given playoff winner selected after top two")
        let duplicate=try run(edit(prepared){$0["playoffs"] = .object(["Championship":n(6)])})
        try check(members(duplicate,"Premier League") == members(ordinary,"Premier League"),"duplicate playoff candidate uniqued then original order fallback")
        try check(ordinary.state["national_exchange"]?["promoted_clubs"]?.array?.count == 1 && ordinary.state["national_exchange"]?["relegated_clubs"]?.array == [n(23)],"balanced League Two one national exchange")
        try check(try run(prepared) == ordinary,"same original input/seed determinism")
        try check(ordinary.state["national_exchange"]?["promoted"] != n(999),"old national exchange not an input override")
        let shortfall=try edit(w){w in
            for k in 24..<30{club(&w,k){$0["country"] = .string("France")}}
            w["fixtures"] = .array([fixture(0,1),fixture(2,3),fixture(4,5)])
        }
        let exhausted=try run(shortfall),np=exhausted.state["national_exchange"]!["promoted_clubs"]!.array!
        try check(np.count == 4 && Set(np.compactMap{$0.integer})==Set((30..<34).map{Int64($0)}),"shrinking national pool exhaustion without invented replacement")
        try check(exhausted.state["national_exchange"]?["relegated_clubs"]?.array == [],"deficit has no national relegation")
        try check(members(exhausted,"League Two").count == 4,"pool exhaustion does not repair unmet target")
        let surplus=try edit(w){w in for k in 24..<30{club(&w,k){$0["country"] = .string("England")}};w["fixtures"] = .array([fixture(30,31),fixture(32,33)])}
        let oversize=try run(surplus)
        try check(oversize.state["national_exchange"]?["promoted_clubs"]?.array == [] && oversize.state["national_exchange"]?["relegated_clubs"]?.array?.count == 4,"surplus relegates excess with no national promotions")
        try check(members(oversize,"League Two").count == 6,"top-down dynamic balancing restores source target")
        let excluded=try run(edit(w){$0["fixtures"] = .array([fixture(30,24)])})
        try check(excluded.state["national_exchange"]?["promoted_clubs"]?.array?.contains(n(30)) == false,"Super promotion excluded from national shrinking pool")
        try check(automatic.state["clubs"]?.array?[29]["division"] == .string("European non-league"),"non-English Super relegation returns Europe")
        let sparseInput=try edit(prepared){w in for k in 30..<33{club(&w,k){$0["division"] = .string("European non-league")}}}
        let sparse=try run(sparseInput)
        try check(sparse.state["tables"]?.object != nil && sparse.state["tables"]?["33"]?["club_key"] == n(33),"new sparse table remains object, no padded holes")
        try check(sparse.state["tables"]?["30"] == nil && sparse.state["tables"]?["33"]?["rank"] == nil,"no invented missing rows/rank")
        try check(sparse.state["tables"]?["0"] == w.state["tables"]?.array?[0] && sparse.state["tables"]?["23"] == w.state["tables"]?.array?[23],"existing and now relegated rows preserved")
        let nullInput=try edit(sparseInput){root in var table=Dictionary(uniqueKeysWithValues:root["tables"]!.array!.enumerated().map{(String($0.offset),$0.element)});table["33"] = .null;root["tables"] = .object(table)}
        try check(try run(nullInput).state["tables"]?["33"]?["points"] == n(0),"isset-null table replaced with exact zero row")
        let report=automatic.state["last_season_movement"]!["divisions"]!.array!
        try check(report.map{$0["division"]!} == ["Euro Super League","Premier League","Championship","League One","League Two","English non-league","European non-league"].map{V.string($0)},"seven fixed report categories including empty ones")
        for section in report {for key in ["promoted","relegated"]{let rows=section[key]!.array!,names=rows.map{$0["club_name"]!.string!};try check(names==names.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)},"report names sorted")}}
        try check(automatic.state["last_season_movement"]?["season"] == n(3),"report records current source season")
        let replay=try run(ordinary)
        try check(replay != ordinary,"no invented once-only or idempotent apply guard")
        let twoPerDivision=try edit(prepared){w in var ds=w["divisions"]!.array!;for i in 0..<4{var d=ds[i].object!;d["clubs"] = .array(Array(d["clubs"]!.array!.prefix(2)));ds[i] = .object(d)};w["divisions"] = .array(ds);w["playoffs"] = .object(["Championship":n(6),"League One":n(12),"League Two":n(18)])}
        _=try run(twoPerDivision)
        try failure(.unsupportedShape,edit(twoPerDivision){$0["playoffs"] = .object([:])})
        let absent=try edit(w){$0["divisions"] = .array([])}
        try failure(.missingDivision("Euro Super League"),absent,prepare:true)
        try check(API.Failure.missingDivision("Premier League").message == "The Premier League division is unavailable.","exact named source error")
        try failure(.missingDivision("Premier League"),edit(w){$0["super_league_exchange"] = .object([:]);$0["divisions"] = .array([$0["divisions"]!.array![4]])})
        for value:V? in [nil,.null] {
            try failure(.unsupportedShape,edit(w){root in root["super_league_exchange"] = .object([:]);var ds=root["divisions"]!.array!,s=ds[4].object!;s["clubs"]=value;ds[4] = .object(s);root["divisions"] = .array(ds)})
        }
        try failure(.missingRankedTable(24),edit(w){var ts=$0["tables"]!.array!;ts[24] = .null;$0["tables"] = .array(ts)},prepare:true)
        try failure(.arithmeticOverflow,edit(w){table(&$0,24){$0["goals_for"] = .integer(Int64.max);$0["goals_against"] = .integer(Int64.min)}},prepare:true)
        try failure(.unsupportedShape,edit(w){$0["super_league_exchange"] = .object(["promoted":.array([.string("0")])])})
        try failure(.malformedWorld,edit(w){$0["super_league_exchange"] = .object(["promoted":.array([n(999)])])})
        try failure(.unsupportedShape,edit(prepared){club(&$0,6){$0["name"] = .string("10")}})
        // Complete actual generated world; apply is a labelled component invocation, not a completed season.
        let generated=try LocalWorldFactory(bundle:GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1]))).create(baseSeed:161803)
        let complete=try run(generated)
        try check(complete.state["clubs"]?.array?.count == 176 && complete.state["divisions"]?.array?.count == 5,"normal complete generated world supported")
        let promotedKey=Int(complete.state["national_exchange"]!["promoted"]!.integer!)
        let promotedTable=complete.state["tables"]?.array.flatMap{$0.indices.contains(promotedKey) ? $0[promotedKey]:nil} ?? complete.state["tables"]?[String(promotedKey)]
        try check(promotedKey>=80 && promotedTable?["club_key"] == n(promotedKey) && promotedTable?["rank"] == nil,"actual generated nonleague promotion grows tables without fake rank")
        print("PASS \(checks) native season-movement unit checks; PHP parity PENDING explicit user approval")
    }
}
