import Foundation

@main struct MatchCalendarTests {
    typealias V=LocalJSONValue
    typealias API=LocalMatchCalendar
    static var checks=0
    enum TestFailure:Error{case failed(String)}
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func check(_ condition:@autoclosure () throws->Bool,_ label:String)throws{guard try condition() else{throw TestFailure.failed(label)};checks+=1}
    static func fixture(_ date:String="2026-08-08",home:Int=2,away:Int=3,goals:V = .null,competition:String="Premier League",round:Int=1,final:V = .bool(false))->V {
        .object(["date":.string(date),"home_club_key":n(home),"away_club_key":n(away),"home_goals":goals,"competition":.string(competition),"round":n(round),"is_final":final])
    }
    static func base()throws->LocalWorldState {try LocalWorldState(state:.object(["human_club_key":n(0),"fixtures":.array([fixture()]),"calendar":.object(["stage":.string("pre-season"),"friendly_opponents":.array([]),"friendly_results":.array([])])]))}
    static func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState{var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))}
    static func cal(_ w:inout [String:V],_ body:(inout [String:V])->Void){var c=w["calendar"]?.object ?? [:];body(&c);w["calendar"] = .object(c)}
    static func error(_ expected:API.Failure,_ body:()throws->Void)throws{do{try body()}catch let actual as API.Failure{try check(actual == expected,"exact error \(expected)");return};throw TestFailure.failed("expected \(expected)")}
    static func sequence(_ w:LocalWorldState,_ index:Int,_ friendly:Bool)throws {let original=w;try API.assertFixtureSequence(world:w,fixtureIndex:index,isFriendly:friendly);try check(original == w,"sequence read purity")}
    static func next(_ w:LocalWorldState,_ completed:Int=5)throws->Int{let original=w,result=try API.nextScheduledWeek(world:w,completedWeek:completed);try check(original == w,"next read purity");return result}
    static func week(_ w:LocalWorldState,_ date:String)throws->Int{let original=w,result=try API.seasonWeek(world:w,date:date);try check(original == w,"week read purity");return result}
    static func main()throws {
        setbuf(stdout,nil)
        let world=try base()
        for(date,expected)in [("2026-07-10",1),("2026-07-11",1),("2026-07-17",1),("2026-07-18",2),("2026-08-01",4),("2026-08-08",5),("2027-07-03",52),("2099-01-01",52)] {try check(try week(world,date)==expected,"anchor day/week/clamp \(date)")}
        let leap=try edit(world){$0["fixtures"] = .array([fixture("2024-03-28")])}
        try check(try week(leap,"2024-02-29")==1 && week(leap,"2024-03-07")==2,"Gregorian leap day")
        let year=try edit(world){$0["fixtures"] = .array([fixture("2027-01-15")])}
        try check(try week(year,"2026-12-25")==2,"year crossing")
        let shuffled=try edit(world){$0["fixtures"] = .array([fixture("2026-09-05"),fixture("2026-08-08")])}
        try check(try week(shuffled,"2026-08-08")==1,"fixtures[0] date anchor not earliest date")
        for date in ["2026-02-29","2024-02-30","2026-04-31","2026-13-01","2026-00-10","2026-08-00","2026-8-08","2026-08-08T00:00:00Z","tomorrow","0000-01-01","1899-12-31","1900-02-29","10000-01-01","２０２６-08-08"] {try error(.unsupportedDate){_=try week(world,date)}}
        let dst=try edit(world){$0["fixtures"] = .array([fixture("2026-04-11")])}
        try check(try week(dst,"2026-03-21")==2 && week(dst,"2026-03-28")==3 && week(dst,"2026-04-04")==4,"UTC week steps across local DST")
        try check(try next(world,4)==5 && next(world,52)==52 && next(world,-3)==(-2),"empty fallback upper cap and no lower clamp")
        try error(.arithmeticOverflow){_=try next(world,Int.max)}
        let invalidAnchor=try edit(world){$0["fixtures"] = .array([fixture("bad")])}
        try error(.unsupportedDate){_=try next(invalidAnchor)}
        let four=try edit(world){w in cal(&w){$0["friendly_opponents"] = .array([.null,.bool(false),n(0),.string("unused")])}}
        try check(try next(four,30)==1,"pending first friendly can move back from completedWeek")
        let dense=try edit(four){w in cal(&w){$0["friendly_results"] = .array([.bool(false),n(0),.array([]),.object([:])])}}
        try check(try next(dense,4)==5,"all false/zero/empty results are isset")
        let sparse=try edit(four){w in cal(&w){$0["friendly_opponents"] = .object(["1":.null,"3":n(999)]);$0["friendly_results"] = .object(["3":.bool(false)])}}
        try check(try next(sparse,40)==2,"sparse opponent keys rather than dense count")
        let nullSlot=try edit(four){w in cal(&w){$0["friendly_results"] = .object(["0":.bool(false),"1":.null,"2":n(0),"3":.array([])])}}
        try check(try next(nullSlot)==2,"null is pending unlike false or zero")
        for key in ["01","-1","4","slot","+1"] {try error(.unsupportedShape){_=try next(edit(world){w in cal(&w){$0["friendly_opponents"] = .object([key:.null])}})}}
        try error(.unsupportedShape){_=try next(edit(world){w in cal(&w){$0["friendly_results"] = .array(Array(repeating:.null,count:5))}})}
        let home=try edit(world){$0["fixtures"] = .array([fixture(),fixture("2026-08-22",home:0,away:1)])}
        let away=try edit(world){$0["fixtures"] = .array([fixture(),fixture("2026-08-15",home:1,away:0)])}
        try check(try next(home)==7 && next(away)==6,"remaining human home/away dates")
        let played=try edit(world){$0["fixtures"] = .array([fixture(),fixture("2026-07-11",home:0,away:1,goals:n(0))])}
        try check(try next(played,8)==9,"zero-goal score means played")
        let unrelated=try edit(world){$0["fixtures"] = .array([fixture(),fixture("2026-07-11",home:4,away:5)])}
        try check(try next(unrelated,8)==9,"unrelated nonfinal skipped")
        for (competition,round,flag,included) in [("FA Cup",7,V.bool(true),true),("League Cup",7,V.bool(true),true),("European Cup",1,V.bool(true),true),("Cup Winners' Cup",1,V.bool(true),false),("UEFA Cup",1,V.bool(true),false),("FA Cup",6,V.bool(true),false),("League Cup",7,V.integer(1),false),("Unknown",7,V.bool(true),false)] {
            let w=try edit(world){$0["fixtures"] = .array([fixture(),fixture("2026-07-25",competition:competition,round:round,final:flag)])}
            try check(try next(w,10)==(included ? 3:11),"actual watchable predicate \(competition)/\(round)/\(flag)")
        }
        let earliest=try edit(home){w in var rows=w["fixtures"]!.array!;rows.append(fixture("2026-07-18",home:0,away:1));w["fixtures"] = .array(rows)}
        try check(try next(earliest,50)==2,"candidate dates sorted not fixture insertion order")
        // Only selected minimum is parsed: later irrelevant unsupported date text is not a global validation gate.
        let laterText=try edit(home){w in var rows=w["fixtures"]!.array!;rows.append(fixture("zzz",home:0,away:1));w["fixtures"] = .array(rows)}
        try check(try next(laterText)==7,"only chosen date parsed after lexical sort")
        try sequence(world,-4,true)
        try error(.nextFriendlyRequired){try sequence(world,-3,true)}
        try error(.fourFriendliesRequired){try sequence(world,0,false)}
        let countFour=try edit(world){w in cal(&w){$0["friendly_results"] = .array([.null,.null,.null,.null])}}
        try sequence(countFour,999,false)
        let sparseCount=try edit(world){w in cal(&w){$0["friendly_results"] = .object(["0":.null,"3":.null])}}
        try sequence(sparseCount,-2,true)
        try error(.nextFriendlyRequired){try sequence(sparseCount,-3,true)}
        let countVsIsset=try edit(four){w in cal(&w){$0["friendly_results"] = .array([.null])}}
        try sequence(countVsIsset,-3,true)
        try check(try next(countVsIsset)==1,"null counts for sequence while its slot remains pending")
        for stage in ["close-season","preseason-weeks"] {
            let w=try edit(world){w in cal(&w){$0["stage"] = .string(stage)};w["fixtures"] = .array([fixture(goals:n(0))])}
            try error(.summerTrainingRequired){try sequence(w,Int.max,true)}
        }
        let started=try edit(world){$0["fixtures"] = .array([fixture(goals:n(0),competition:"Unrelated competition")])}
        try error(.preseasonFinished){try sequence(started,-4,true)}
        try sequence(started,999,false)
        let shortCircuited=try edit(started){w in var rows=w["fixtures"]!.array!;rows.append(.null);w["fixtures"] = .array(rows)}
        try sequence(shortCircuited,999,false)
        try error(.preseasonFinished){try sequence(shortCircuited,-4,true)}
        let unrelatedMissing=try LocalWorldState(state:.object(["fixtures":.array([.object(["home_goals":n(0)])])]))
        try sequence(unrelatedMissing,Int.max,false)
        let noDates=try LocalWorldState(state:.object(["fixtures":.array([.object(["home_goals":.null])])]))
        try sequence(noDates,-4,true)
        try error(.arithmeticOverflow){try sequence(noDates,Int.max,true)}
        try error(.malformedWorld){_=try week(edit(world){$0["fixtures"] = .array([])},"2026-07-11")}
        try error(.unsupportedShape){_=try next(edit(world){$0["fixtures"] = .array([fixture(),.null])})}
        try error(.unsupportedShape){try sequence(edit(world){$0["fixtures"] = .array([.object([:])])},0,false)}
        for (error,message) in [(API.Failure.summerTrainingRequired,"Complete summer preseason training before playing a friendly."),(.preseasonFinished,"Pre-season has already finished."),(.nextFriendlyRequired,"Play the next pre-season friendly first."),(.fourFriendliesRequired,"Complete the four pre-season friendlies before the league begins.")] {try check(error.message==message,"exact source business error text")}
        try check(world == base(),"all source values unchanged after failure and success paths")
        print("PASS \(checks) native calendar/fixture-sequence unit checks; PHP parity PENDING explicit user approval")
    }
}
