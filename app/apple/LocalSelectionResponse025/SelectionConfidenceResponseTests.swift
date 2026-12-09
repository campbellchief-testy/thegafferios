import Foundation

/// Native behavioral units; no captured PHP expectations or parity tools.
@main struct SelectionConfidenceResponseTests {
    typealias V=LocalJSONValue
    typealias API=LocalSelectionConfidenceResponse
    static var checks=0
    enum TestFailure:Error{case failed(String)}
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func check(_ value:@autoclosure () throws->Bool,_ label:String)throws{guard try value() else{throw TestFailure.failed(label)};checks+=1}
    static func player(_ key:Int=0,club:Int=7,confidence:Int=230,ability:Int=255)->V {
        .object(["player_key":n(key),"club_key":n(club),"confidence":n(confidence),"ability":n(ability),"assessment_seed":n(321),"form":n(128),"skill":.string("stale"),"unknown":.array([n(9)])])
    }
    static func world(_ players:[V],starting:V = .array([.integer(0)]),ratings:V = .object(["0":.integer(59)]))throws->LocalWorldState {
        try LocalWorldState(state:.object(["human_club_key":n(0),"players":.array(players),"last_managed_selection":.object(["starting":starting,"ratings":ratings,"unknown":n(1)]),"confidence_runs":.object(["7":n(5)]),"unrelated":.array([.string("unchanged")])]))
    }
    static func edit(_ w:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState {var root=w.state.object!;body(&root);return try LocalWorldState(state:.object(root))}
    static func selection(_ bench:[Int]=[0],starting:[Int]=[])->LocalMatchSelection {LocalMatchSelection(starting:starting,bench:bench,formation:"deliberately-not-validated")}
    static func run(_ w:LocalWorldState,club:Int=7,bench:[Int]=[0],starting:[Int]=[])throws->LocalWorldState {
        let original=w,s=selection(bench,starting:starting)
        let result=try API.apply(world:w,clubKey:club,selection:s)
        try check(w == original,"caller input immutable on success")
        for key in ["last_managed_selection","confidence_runs","human_club_key","unrelated"] {try check(result.state[key] == w.state[key],"unrelated \(key) untouched")}
        return result
    }
    static func row(_ w:LocalWorldState,_ index:Int=0)->V{w.state["players"]!.array![index]}
    static func failure(_ expected:API.Failure,_ w:LocalWorldState)throws {
        let original=w
        do{_=try API.apply(world:w,clubKey:7,selection:selection())}catch let error as API.Failure{try check(error == expected,"exact typed failure \(expected)");try check(w == original,"throw keeps entire caller value");return};throw TestFailure.failed("expected \(expected)")
    }
    static func main()throws {
        setbuf(stdout,nil)
        let minimal=try LocalWorldState(state:.object(["sentinel":.array([n(1)])]))
        try check(try run(minimal) == minimal,"missing previous returns identical minimal world")
        for prior:V in [.null,.integer(0),.string("prior"),.bool(true),.number(1.5)] {
            let w=try edit(minimal){$0["last_managed_selection"]=prior}
            try check(try run(w) == w,"nonarray prior genuine early return")
        }
        let empty=try world([]),emptyPrevious=try edit(empty){$0["last_managed_selection"] = .array([])}
        try check(try run(emptyPrevious) == emptyPrevious,"empty PHP-array previous supported")
        let high=try world([player()]),changed=try run(high)
        try check(row(changed)["confidence"] == n(195),"previous starter dropped at230 loses35")
        try check(row(changed)["skill"] == .string("Ace"),"actual observed skill refreshed from stale high-ability field")
        try check(row(changed)["ability"] == row(high)["ability"] && row(changed)["form"] == row(high)["form"] && row(changed)["assessment_seed"] == row(high)["assessment_seed"] && row(changed)["unknown"] == row(high)["unknown"],"all other player fields retained")
        for(initial,expected)in [(229,229),(230,195),(239,204),(240,204),(255,204),(400,204)] {
            let output=try run(world([player(confidence:initial)]))
            try check(row(output)["confidence"] == n(expected),"high confidence threshold/cap \(initial)")
            try check(row(output)["skill"] == .string(initial == 229 ? "stale":"Ace"),"skill changes only on reached branch")
        }
        for(confidence,rating,expected)in [(114,59,129),(115,59,115),(114,60,114),(0,59,15),(-10,59,5)] {
            let output=try run(world([player(confidence:confidence,ability:0)],ratings:.array([n(rating)])))
            try check(row(output)["confidence"] == n(expected),"low confidence and integer rating \(confidence)/\(rating)")
            if expected != confidence {try check(row(output)["skill"] == .string("None"),"actual low ability observation refreshed")}
            else{try check(row(output)["skill"] == .string("stale"),"no branch keeps stale skill exactly")}
        }
        for rating:V in [.number(59),.string("59"),.bool(false),.null] {
            let input=try world([player(confidence:114)],ratings:.object(["0":rating]))
            try check(try run(input) == input,"strict integer prior rating excludes \(rating)")
        }
        let missingRating=try world([player(confidence:114)],ratings:.object([:]))
        try check(try run(missingRating) == missingRating,"missing rating no improvement")
        let highNoRating=try run(world([player()],ratings:.object([:])))
        try check(row(highNoRating)["confidence"] == n(195),"high confidence independent of prior rating")
        let repeated=try run(world([player(confidence:90,ability:0)])),again=try run(repeated),third=try run(again)
        try check(row(repeated)["confidence"] == n(105) && row(again)["confidence"] == n(120) && row(third)["confidence"] == n(120),"repeat improvement without invented idempotency until threshold")
        for input in [try world([player(club:8)]),try world([player()],starting:.array([n(1)]))] {try check(try run(input) == input,"other club or absent previous starter untouched")}
        try check(try run(high,bench:[]) == high,"not on current bench untouched")
        try check(try run(high,bench:[999]) == high,"unknown bench key does not invent player")
        let contradiction=try run(high,bench:[0],starting:[0])
        try check(row(contradiction)["confidence"] == n(195),"current starting not read or validated")
        let duplicatedIDs=try run(world([player()],starting:.array([n(0),n(0),n(0)])),bench:[0,0,0])
        try check(row(duplicatedIDs)["confidence"] == n(195),"duplicate list IDs do not apply multiple times")
        let duplicateRows=try run(world([player(),player()]))
        try check(row(duplicateRows,0)["confidence"] == n(195) && row(duplicateRows,1)["confidence"] == n(195),"duplicate player rows each processed in order")
        let special=try world([.object(player().object!.merging(["registered":.bool(false),"squad_status":.string("reserve"),"injury_matches":n(5)]){_,new in new})])
        try check(row(try run(special))["confidence"] == n(195),"no human/registration/injury/squad-status admission invented")
        let strictStart=try world([player()],starting:.array([.string("0"),.bool(false),.number(0),.null]))
        try check(try run(strictStart) == strictStart,"strict previous-start membership")
        let associativeStarters=try run(world([player()],starting:.object(["slot":n(0)])))
        try check(row(associativeStarters)["confidence"] == n(195),"associative previous-start values have strict membership")
        let sparse=try run(world([player(4,confidence:114,ability:0)],starting:.array([n(4)]),ratings:.object(["4":n(59)])),bench:[4])
        try check(row(sparse)["confidence"] == n(129),"sparse canonical rating key")
        let negative=try run(world([player(-1,club:-7,confidence:114,ability:0)],starting:.array([n(-1)]),ratings:.object(["-1":n(59)])),club:-7,bench:[-1])
        try check(row(negative)["confidence"] == n(129),"no invented nonnegative club/player gate")
        let untouchedMalformed=try world([.object(["player_key":n(1),"club_key":n(7),"ability":.bool(false),"form":.string("unused")])])
        try check(try run(untouchedMalformed) == untouchedMalformed,"untouched skill/confidence inputs not overvalidated")
        let noChangeMalformed=try world([.object(["player_key":n(0),"club_key":n(7),"confidence":n(115),"ability":.null])])
        try check(try run(noChangeMalformed) == noChangeMalformed,"unchanged confidence branch does not read skill fields")
        let ordered=try run(world([player(2),player(0),player(1)],starting:.array([n(0)])))
        try check(ordered.state["players"]!.array!.map{$0["player_key"]!} == [n(2),n(0),n(1)],"player row order preserved")
        try check(row(ordered,0)["skill"] == .string("stale") && row(ordered,1)["skill"] == .string("Ace") && row(ordered,2)["skill"] == .string("stale"),"only affected row changed")
        try failure(.malformedWorld,edit(minimal){$0["last_managed_selection"] = .object([:])})
        try failure(.unsupportedShape,edit(high){$0["last_managed_selection"] = .array([n(1)])})
        try failure(.malformedPlayer,world([.null]))
        try failure(.malformedPlayer,world([.object(["player_key":n(0),"club_key":n(7),"confidence":.bool(true)])]))
        try failure(.unsupportedShape,world([player()],starting:.bool(false)))
        try failure(.unsupportedShape,world([player()],ratings:.object(["00":n(59)])))
        let overflow=try world([.object(player().object!.merging(["ability":.integer(Int64.max)]){_,new in new})])
        try failure(.arithmeticOverflow,overflow)
        let partial=try world([player(),.object(["player_key":n(0),"club_key":n(7),"confidence":n(230)])])
        try failure(.malformedPlayer,partial)
        try check(row(partial)["confidence"] == n(230),"later failure does not expose first row mutation")
        print("PASS \(checks) native selection-confidence unit checks; PHP parity PENDING explicit user approval")
    }
}
