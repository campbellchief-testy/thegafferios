import Foundation

/// Explicitly derived native unit contexts; no PHP expected-data producer or comparison.
@main struct MatchNarrativeTests {
    typealias V=LocalJSONValue
    static var checks=0
    enum TestFailure:Error {case failed(String)}
    static func check(_ condition:@autoclosure () throws->Bool,_ label:String)throws {guard try condition() else{throw TestFailure.failed(label)};checks+=1}
    static func n(_ i:Int)->V{.integer(Int64(i))}
    static func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState {var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))}
    static func fixture(_ hg:V = .integer(2),_ ag:V = .integer(0))->V {.object(["home_club_key":n(0),"away_club_key":n(1),"home_goals":hg,"away_goals":ag,"competition":.string("League test")])}
    static func context(division:String="Euro Super League",rank:Int=8,played:Int=0,points:Int=20)throws->LocalWorldState {
        let clubs=(0..<16).map{V.object(["club_key":n($0),"name":.string("Club \($0)"),"division":.string(division)])}
        var tables=(0..<16).map{V.object(["rank":n($0+1),"played":n(played),"points":n(30-$0)])}
        tables[0] = .object(["rank":n(rank),"played":n(played),"points":n(points)])
        return try LocalWorldState(state:.object(["human_club_key":n(7),"clubs":.array(clubs),"fixtures":.array([fixture()]),"active_fixture_index":n(0),"calendar":.object(["season":n(3),"tick":n(17)]),"divisions":.array([.object(["name":.string(division),"clubs":.array((0..<16).map(n))])]),"tables":.array(tables),"living":.object(["board":.object(["chairman_profile":.object(["patience":n(55),"ambition":n(55)])])]),"economy":.object(["wage_budget_minor_units":n(100),"weekly_payroll_minor_units":n(100)]),"cups":.object([:]),"european_competitions":.object([:])]))
    }
    static func table(_ w:inout [String:V],_ key:Int,_ body:(inout [String:V])->Void) {var rows=w["tables"]!.array!,row=rows[key].object!;body(&row);rows[key] = .object(row);w["tables"] = .array(rows)}
    static func profile(_ w:inout [String:V],patience:Int=55,ambition:Int=55) {w["living"] = .object(["board":.object(["chairman_profile":.object(["patience":n(patience),"ambition":n(ambition)])])])}
    static func run(_ w:LocalWorldState,_ narrative:V = .object([:]),key:Int=0,confidence:Int=65,change:Int=0)throws->V {
        let before=w,prior=narrative
        let value=try LocalMatchNarrative.recordMatch(world:w,clubKey:key,narrative:narrative,boardConfidence:confidence,boardChange:change)
        try check(before == w && prior == narrative,"caller world and narrative immutable")
        return value
    }
    static func current(_ output:V)->V {output["current"]!}
    static func failure(_ expected:LocalMatchNarrative.Failure,_ w:LocalWorldState,_ narrative:V = .object([:]))throws {
        let originalWorld=w,originalNarrative=narrative
        do{_=try run(w,narrative)}catch let actual as LocalMatchNarrative.Failure {try check(w == originalWorld && narrative == originalNarrative,"throw preserves caller values");try check(actual == expected,"exact typed failure \(expected)");return};throw TestFailure.failed("expected \(expected)")
    }
    static func main()throws {
        setbuf(stdout,nil)
        let base=try context(),sentinel:V = .object(["unknown":.array([.integer(9)]),"history":.array([])])
        for active:V in [.null,.string("0"),.bool(false),.number(0),n(-1),n(1)] {
            let w=try edit(base){$0["active_fixture_index"]=active;$0["tables"] = .bool(false);$0["calendar"] = .null}
            try check(try run(w,sentinel) == sentinel,"invalid/missing active index preserves arbitrary narrative without unused validation")
        }
        try check(try run(edit(base){$0.removeValue(forKey:"active_fixture_index")},.integer(99)) == n(99),"no active returns scalar sentinel untouched")
        try check(try run(base,sentinel,key:7) == sentinel,"unrelated club early return")
        try check(try run(edit(base){$0["fixtures"] = .array([.null])},sentinel) == sentinel,"non-array fixture early return")
        let home=try run(base,sentinel),away=try run(base,key:1)
        try check(current(home)["result"] == .string("win") && current(home)["opponent"] == .string("Club 1"),"actual home side")
        try check(current(away)["result"] == .string("loss") && current(away)["opponent"] == .string("Club 0"),"nonzero away side independent of human key")
        try check(home["unknown"] == sentinel["unknown"],"unknown narrative fields retained")
        try check(current(home)["season"] == n(3) && current(home)["tick"] == n(17),"source season/tick")
        try check(current(home)["competition"] == .string("League test"),"source competition")
        let unplayed=try run(edit(base){$0["fixtures"] = .array([fixture(.null,.null)])},.array([]))
        try check(current(unplayed)["result"] == .string("draw"),"null scores record source zero-zero draw")
        let missingCompetition=try run(edit(base){var f=fixture().object!;f.removeValue(forKey:"competition");$0["fixtures"] = .array([.object(f)])})
        try check(current(missingCompetition)["competition"] == .string(""),"missing competition default")
        let noDivision=try run(edit(base){$0["divisions"] = .array([]);$0.removeValue(forKey:"tables")})
        try check(current(noDivision)["context"]?["kind"] == .string("none"),"no-division context and missing table defaults")
        try check(current(noDivision)["context"]?["detail"] == .string(""),"no-division exact detail")
        let champions=try context(rank:1,played:30,points:100),firstTitle=try run(champions)
        try check(current(firstTitle)["context"]?["kind"] == .string("champions"),"strict clinched title")
        try check(current(firstTitle)["context"]?["championship_clinched_now"] == .bool(true),"new title marker")
        try check(firstTitle["league_title_clinched_tick"] == n(17),"first clinch tick")
        try check(current(firstTitle)["chairman_statement"] == .string("Club 0 are champions. This is a magnificent achievement for the manager, the players and every supporter."),"new champion chairman exact text")
        try check(current(firstTitle)["dressing_room_reaction"] == .string("Jubilant players celebrated becoming league champions together before dedicating the title to the supporters."),"new champion dressing text")
        let repeated=try run(champions,firstTitle)
        try check(current(repeated)["context"]?["championship_clinched_now"] == .bool(false),"repeat title marker false")
        try check(repeated["history"]?.array?.count == 2,"repeated record intentionally appends")
        try check(current(repeated)["chairman_statement"] == .string("The title has already been secured, and the champions must maintain the standards that carried them to it."),"held title chairman")
        let zeroTick=try run(champions,.object(["league_title_clinched_tick":n(0)]))
        try check(zeroTick["league_title_clinched_tick"] == n(0),"existing tick zero not overwritten")
        let equalMaximum=try run(edit(champions){table(&$0,1){$0["played"] = n(29);$0["points"] = n(97)}})
        try check(current(equalMaximum)["context"]?["kind"] == .string("title-race"),"equal rival maximum does not clinch")
        let command=try edit(context(rank:1,played:10,points:50)){table(&$0,1){$0["points"] = n(40)}}
        for (goals,result) in [(fixture(),"win"),(fixture(n(0),n(1)),"loss"),(fixture(n(1),n(1)),"draw")] {
            let output=try run(edit(command){$0["fixtures"] = .array([goals])})
            try check(current(output)["context"]?["kind"] == .string("title-race"),"commanding title context \(result)")
            try check(current(output)["chairman_statement"]?.string?.contains("commanding") == true,"commanding title chairman \(result)")
            try check(current(output)["dressing_room_reaction"]?.string?.contains(result == "win" ? "decisive":"commanding") == true,"commanding title dressing \(result)")
        }
        let narrow=try edit(command){table(&$0,1){$0["points"] = n(41)};$0["fixtures"] = .array([fixture(n(0),n(1))]);profile(&$0,patience:39)}
        try check(current(try run(narrow))["chairman_statement"] == .string("A club in a title race cannot accept afternoons like this. I expect an immediate response."),"noncommanding title impatience")
        let patient=try run(edit(narrow){profile(&$0,patience:40)})
        try check(current(patient)["chairman_statement"] == .string("The title race is not decided by one setback. We remain behind the manager and the players."),"title patience boundary forty")
        let europe=try edit(context(division:"Premier League",rank:2,played:10,points:40)){table(&$0,1){$0["rank"] = n(1);$0["points"] = n(70)};table(&$0,2){$0["rank"] = n(3);$0["points"] = n(39)}}
        let inside=try run(europe)
        try check(current(inside)["context"]?["kind"] == .string("european-race") && current(inside)["context"]?["is_inside_target"] == .bool(true),"Europe inside after title exclusion")
        try check(current(inside)["context"]?["detail"] == .string("1 point clear of the European qualification places line with 20 league matches remaining."),"Europe exact singular grammar")
        let outsideWorld=try edit(europe){table(&$0,0){$0["rank"] = n(3);$0["points"] = n(38)};table(&$0,2){$0["rank"] = n(2);$0["points"] = n(40)}}
        for (f,result,chair) in [(fixture(),"win","European football remains an achievable target. This result must be the start of a sustained push."),(fixture(n(0),n(1)),"loss","The route into Europe is becoming harder. The standards in the remaining matches must rise."),(fixture(n(1),n(1)),"draw","European qualification is still within reach, but opportunities cannot continue to pass us by.")] {
            let output=try run(edit(outsideWorld){$0["fixtures"] = .array([f])})
            try check(current(output)["context"]?["is_inside_target"] == .bool(false),"Europe outside \(result)")
            try check(current(output)["chairman_statement"] == .string(chair),"Europe outside chairman exact \(result)")
        }
        let precedence=try run(edit(europe){table(&$0,1){$0["points"] = n(45)}})
        try check(current(precedence)["context"]?["kind"] == .string("title-race"),"title takes precedence over Europe")
        for (f,chair) in [(fixture(n(0),n(1)),"Our European position has taken a setback, but we retain the opportunity to respond."),(fixture(n(1),n(1)),"We remain in a European place, although the chasing clubs are applying pressure.")] {
            try check(current(try run(edit(europe){$0["fixtures"] = .array([f])}))["chairman_statement"] == .string(chair),"inside Europe loss/draw exact text")
        }
        let fallbackLeader=try run(context(rank:3,played:10,points:20))
        try check(current(fallbackLeader)["context"]?["kind"] == .string("title-race") && current(fallbackLeader)["context"]?["points_gap"] == n(0),"no rank-one table row falls back to first division club")
        let firstDivision=try run(edit(base){w in var divisions=w["divisions"]!.array!;divisions.append(.object(["name":.string("League Two"),"clubs":.array([n(0)])]));w["divisions"] = .array(divisions)})
        try check(current(firstDivision)["context"]?["kind"] == .string("top-half"),"first containing division wins")
        let sparse=try run(edit(base){$0["tables"] = .object(["0":.object(["rank":n(8)])])})
        try check(current(sparse)["context"]?["kind"] == .string("top-half"),"canonical keyed tables and absent row defaults")
        let promotion=try edit(context(division:"Championship",rank:4,played:10,points:29)){table(&$0,1){$0["rank"] = n(1);$0["points"] = n(70)};table(&$0,2){$0["rank"] = n(3);$0["points"] = n(30)}}
        let promoted=try run(promotion)
        try check(current(promoted)["context"]?["kind"] == .string("promotion-race"),"promotion context")
        try check(current(promoted)["chairman_statement"] == .string("Promotion is the opportunity in front of us. This result must become another step, not a destination."),"promotion chairman")
        let relegation=try edit(context(division:"Premier League",rank:12,played:10,points:20)){table(&$0,13){$0["rank"] = n(14);$0["points"] = n(13)};table(&$0,1){$0["points"] = n(80)}}
        for gap in [6,7] {
            let w=try edit(relegation){table(&$0,13){$0["points"] = n(20-gap)};$0["fixtures"] = .array([fixture(n(0),n(1))])}
            let output=try run(w)
            try check(current(output)["context"]?["kind"] == .string("relegation-battle"),"relegation safe context")
            try check(current(output)["chairman_statement"]?.string?.contains(gap == 7 ? "no cause for panic":"continue to back") == true,"safe cushion six/seven boundary")
            try check(current(output)["dressing_room_reaction"]?.string?.contains(gap == 7 ? "cushion":"sombre") == true,"safe dressing cushion boundary")
        }
        let danger=try edit(relegation){table(&$0,0){$0["rank"] = n(15)};$0["fixtures"] = .array([fixture(n(0),n(1))])}
        for (patience,confidence,urgent) in [(39,40,true),(40,39,true),(40,40,false)] {
            let output=try run(edit(danger){profile(&$0,patience:patience)},confidence:confidence)
            try check(current(output)["chairman_statement"]?.string?.contains(urgent ? "Results must improve now":"continue to back") == true,"danger patience/confidence boundaries")
        }
        let leagueTwo=try run(edit(context(division:"League Two",rank:16,played:10,points:1)){table(&$0,1){$0["points"] = n(80)};table(&$0,2){$0["points"] = n(50)}})
        try check(current(leagueTwo)["context"]?["kind"] == .string("relegation-battle"),"League Two one-place relegation")
        let euro=try run(context(rank:16,played:10,points:1))
        try check(current(euro)["context"]?["kind"] == .string("mid-table"),"Euro Super League no relegation or promotion")
        let ordinal=try run(context(rank:11,played:0))
        try check(current(ordinal)["context"]?["detail"] == .string("11th place with 30 league matches remaining."),"ordinal eleven")
        for ambition in [79,80] {
            let output=try run(edit(base){profile(&$0,ambition:ambition)})
            try check(current(output)["chairman_statement"]?.string?.contains(ambition == 80 ? "ambition":"deserve credit") == true,"ordinary win ambition79/80")
        }
        let draw=try edit(base){$0["fixtures"] = .array([fixture(n(1),n(1))])},loss=try edit(base){$0["fixtures"] = .array([fixture(n(0),n(1))])}
        for change in [-3,-4] {let output=try run(draw,change:change);try check(current(output)["chairman_statement"]?.string?.contains(change == -4 ? "point is welcome":"progress to recognise") == true,"draw change boundary")}
        for change in [-2,-3] {let output=try run(loss,change:change);try check(current(output)["dressing_room_reaction"]?.string?.contains(change == -3 ? "honest words":"determined to respond") == true,"dressing loss change boundary")}
        for patience in [39,40] {
            let output=try run(edit(loss){profile(&$0,patience:patience)})
            try check(current(output)["chairman_statement"] == .string(patience == 39 ? "The board expects better. Standards must be restored immediately.":"We are disappointed, but the manager has the opportunity to produce the right response."),"ordinary loss patience boundary")
        }
        let impatientDraw=try run(edit(draw){profile(&$0,patience:39)},change:-4)
        try check(current(impatientDraw)["chairman_statement"] == .string("We needed more from that performance. The next match must show greater ambition."),"impatient draw exact text")
        let previousTitle:V = .object(["league_title_clinched":.bool(true),"league_title_clinched_tick":n(0),"history":.array((0..<25).map{.object(["old":n($0)])})])
        let retained=try run(base,previousTitle)
        try check(retained["league_title_clinched"] == .bool(true) && retained["league_title_clinched_tick"] == n(0),"ordinary record retains prior title markers")
        try check(retained["history"]?.array?.count == 20 && retained["history"]?.array?.first?["old"] == n(6),"history last twenty original order")
        let expectations:V = .object(["expectations":.array([.string("filtered"),.object(["category":.string("league"),"target_rank":n(5),"unknown":n(9)]),.object(["category":.string("finance")]),.object(["category":.string("cups")]),.object(["category":.string("unknown"),"status":.string("untouched")]),.array([])])])
        let financial=try edit(base){$0["economy"] = .object(["wage_budget_minor_units":n(100),"weekly_payroll_minor_units":n(101)]);$0["cups"] = .object(["Cup":.object(["winner":n(0)])])}
        let updated=try run(financial,expectations)["expectations"]!.array!
        try check(updated.count == 5 && updated[0]["unknown"] == n(9),"expectation scalar filter/order/unknown fields")
        try check(updated[0]["status"] == .string("at-risk") && updated[1]["status"] == .string("at-risk") && updated[2]["status"] == .string("achieved"),"league finance and actual strict cup winner")
        try check(updated[3]["status"] == .string("untouched") && updated[4] == .array([]),"unknown category and empty PHP array preserved")
        let strictCup=try run(edit(financial){$0["cups"] = .object(["Cup":.object(["winner":.string("0")])]);$0["economy"] = .object(["wage_budget_minor_units":n(0),"weekly_payroll_minor_units":n(999)])},expectations)["expectations"]!.array!
        try check(strictCup[2]["status"] == nil && strictCup[1]["status"] == .string("on-track"),"string cup winner excluded and zero budget on-track")
        let europeanCup=try run(edit(base){$0["european_competitions"] = .object(["EC":.object(["winner":n(0)])])},expectations)
        try check(europeanCup["expectations"]?.array?[2]["status"] == .string("achieved"),"European winner reconciliation")
        for (rank,target,status) in [(1,4,"exceeding"),(6,5,"on-track"),(7,5,"at-risk")] {
            let w=try edit(base){table(&$0,0){$0["rank"] = n(rank)}}
            let narrative:V = .object(["expectations":.array([.object(["category":.string("league"),"target_rank":n(target)])])])
            try check(try run(w,narrative)["expectations"]?.array?.first?["status"] == .string(status),"league target threshold \(status)")
        }
        let defaultTarget=try run(base,.object(["expectations":.array([.object(["category":.string("league")])])]))
        try check(defaultTarget["expectations"]?.array?.first?["status"] == .string("on-track"),"league missing target current-rank fallback")
        try failure(.unsupportedShape,edit(base){$0["fixtures"] = .object(["0":fixture()])})
        try check(try run(edit(base){$0["active_fixture_index"] = .string("0");$0["fixtures"] = .object(["0":fixture()])},.integer(99)) == n(99),"noninteger active index still returns before keyed-fixture admission")
        try failure(.malformedNarrative,base,.string("bad"))
        try failure(.malformedWorld,edit(base){$0["calendar"] = .null})
        try failure(.malformedWorld,edit(base){$0["clubs"] = .array([])})
        try failure(.unsupportedShape,edit(base){$0["tables"] = .bool(false)})
        try failure(.unsupportedShape,edit(base){$0["fixtures"] = .array([fixture(.bool(true),n(0))])})
        try failure(.unsupportedShape,base,.object(["history":.object(["unrepresentable-order":n(1)])]))
        try failure(.arithmeticOverflow,edit(base){table(&$0,0){$0["played"] = n(Int.min)}})
        // Real complete generated world is read-only; active fixture/score are explicitly derived unit inputs.
        let args=CommandLine.arguments,generated=try LocalWorldFactory(bundle:GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))).create(baseSeed:271828)
        let full=try edit(generated){w in w["active_fixture_index"] = n(0);var fs=w["fixtures"]!.array!,f=fs[0].object!;f["home_goals"] = n(1);f["away_goals"] = n(0);fs[0] = .object(f);w["fixtures"] = .array(fs)}
        let key=Int(full.state["fixtures"]!.array![0]["home_club_key"]!.integer!),fullBefore=full
        let fullNarrative=try run(full,key:key)
        try check(current(fullNarrative)["result"] == .string("win") && full == fullBefore,"complete generated world unaffected")
        print("PASS \(checks) native match-narrative unit checks; measured PHP parity PENDING explicit user approval")
    }
}
