import Foundation

/// Native behavioral tests, not PHP equivalence measurements.
@main struct AIManagerAssessmentTests {
    typealias V = LocalJSONValue
    static var checks=0
    enum TestFailure: Error { case failed(String) }
    static func check(_ condition: @autoclosure () throws -> Bool,_ label: String) throws {
        guard try condition() else { throw TestFailure.failed(label) };checks += 1
    }
    static func edit(_ input: LocalWorldState,_ body: (inout [String:V]) -> Void) throws -> LocalWorldState {
        var w=input.state.object!;body(&w);return try LocalWorldState(state:.object(w))
    }
    static func living(_ w: inout [String:V],_ body: (inout [String:V]) -> Void) {
        var l=w["living"]!.object!;body(&l);w["living"] = .object(l)
    }
    static func manager(_ w: inout [String:V],_ body: (inout [String:V]) -> Void) {
        living(&w) { l in var m=l["manager"]!.object!;body(&m);l["manager"] = .object(m) }
    }
    static func search(_ w: inout [String:V],_ body: (inout [String:V]) -> Void) {
        living(&w) { l in var s=l["job_search"]!.object!;body(&s);l["job_search"] = .object(s) }
    }
    static func ai(_ w: inout [String:V],key: Int,_ body: (inout [String:V]) -> Void) {
        living(&w) { l in var rows=l["ai_managers"]!.array!;let name=wName(key);let i=rows.firstIndex{$0["club_name"] == .string(name)}!;var m=rows[i].object!;body(&m);rows[i] = .object(m);l["ai_managers"] = .array(rows) }
    }
    static var names:[String]=[]
    static func wName(_ key:Int)->String { names[key] }
    static func fixture(_ home:Int,_ away:Int,_ hg:V = .integer(0),_ ag:V = .integer(1),date:String="2026-09-05",competition:String="Premier League") -> V {
        .object(["home_club_key":.integer(Int64(home)),"away_club_key":.integer(Int64(away)),"home_goals":hg,"away_goals":ag,"date":.string(date),"competition":.string(competition)])
    }
    static func row(_ world:LocalWorldState,_ key:Int)->V { world.state["living"]!["ai_managers"]!.array!.last{$0["club_name"] == .string(wName(key))}! }
    static func failure(_ expected:LocalAIManagerAssessment.Failure,_ world:LocalWorldState,_ catalogue:LocalCountryCatalogue) throws {
        let original=world
        do { _=try LocalAIManagerAssessment.assess(world:world,catalogue:catalogue,date:"2026-09-05") }
        catch let error as LocalAIManagerAssessment.Failure { try check(error == expected,"exact adapter failure \(expected)");try check(world == original,"throw preserves caller world");return }
        throw TestFailure.failed("expected \(expected)")
    }
    static func main() throws {
        setbuf(stdout,nil)
        let args=CommandLine.arguments,catalogue=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        let generated=try LocalWorldFactory(bundle:GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))).create(baseSeed:314159,humanClubName:"Native Assessment FC")
        // Explicitly derived six-club native unit context. Production still receives a full generated world.
        let small=try edit(generated) { w in
            var clubs=Array(w["clubs"]!.array!.prefix(6))
            for i in clubs.indices { var c=clubs[i].object!;c["strength"] = .integer(Int64(200-i*10));c["reputation"] = .string("Regional");clubs[i] = .object(c) }
            w["clubs"] = .array(clubs);w["players"] = .array(w["players"]!.array!.filter{($0["club_key"]?.integer ?? 999)<6})
            w["divisions"] = .array([.object(["name":.string("Premier League"),"country":.string("England"),"clubs":.array((0..<6).map{.integer(Int64($0))})])])
            w["tables"] = .array((0..<6).map{.object(["club_key":.integer(Int64($0)),"rank":.integer(Int64($0+1)),"played":.integer(12),"points":.integer(12)])})
            w["fixtures"] = .array([]);w["cups"] = .object([:]);w["european_competitions"] = .object([:])
        }
        names=small.state["clubs"]!.array!.map{$0["name"]!.string!}
        var career=LocalLivingCareer(world:small,catalogue:catalogue);try career.ensure();let base=try career.snapshot()
        func run(_ world:LocalWorldState,preferred:Int?=nil) throws -> LocalWorldState { try LocalAIManagerAssessment.assess(world:world,catalogue:catalogue,date:"2026-09-05",preferredClubKey:preferred) }
        let initial=try run(small)
        try check(initial.state["living"]?["ai_managers"]?.array?.count == 5,"fresh ensure creates actual AI managers")
        try check(initial.state["living"]?["unemployed_managers"]?.array?.count == 21,"real pool initialized")
        try check(initial.state["living"]?["youth"]?["trialists"]?.array?.isEmpty == false,"real youth intake runs")
        let settled=try run(base);try check(try run(settled) == settled,"normalized empty-date boundary genuinely unchanged")
        let loss=try edit(base) { w in w["fixtures"] = .array([fixture(1,2)]);ai(&w,key:1){$0["confidence"] = .integer(60);$0["patience"] = .integer(50);$0["poor_run"] = .integer(0)} }
        let assessed=try run(loss)
        try check(row(assessed,1)["assessments"]?.integer == 1,"losing manager assessed")
        try check(row(assessed,1)["confidence"]?.integer == 52,"negative form and patience damping")
        try check(row(assessed,2)["assessments"]?.integer == 0,"winner not assessed")
        try check(row(try run(assessed),1)["assessments"]?.integer == 2,"repeated same-date call deliberately nonidempotent")
        try check(loss.state["living"]?["ai_managers"] != assessed.state["living"]?["ai_managers"],"value result changed")
        try check(row(loss,1)["assessments"]?.integer == 0,"successful call preserves caller input")
        for f in [fixture(1,2,.integer(1),.integer(1)),fixture(1,2,.null,.null),fixture(1,2,date:"2026-09-06"),fixture(0,2)] {
            let input=try edit(base){$0["fixtures"] = .array([f])};let result=try run(input)
            try check(row(result,1)["assessments"]?.integer == 0,"draw/unplayed/other-date/human loss excluded")
        }
        let cup=try run(edit(base){$0["fixtures"] = .array([fixture(1,2,competition:"FA Cup")])})
        try check(row(cup,1)["assessments"]?.integer == 1,"all competition losses considered")
        let duplicateLoss=try run(edit(loss){$0["fixtures"] = .array([fixture(1,2),fixture(1,3)])})
        try check(row(duplicateLoss,1)["assessments"]?.integer == 1,"duplicate losses assess manager once")
        let duplicateManager=try edit(loss){w in living(&w){l in var rows=l["ai_managers"]!.array!;var m=rows[0].object!;m["manager_id"] = .string("duplicate-manager");rows.append(.object(m));l["ai_managers"] = .array(rows)}}
        let duplicateResult=try run(duplicateManager),duplicates=duplicateResult.state["living"]!["ai_managers"]!.array!.filter{$0["club_name"] == .string(wName(1))}
        try check(duplicates.first?["assessments"]?.integer == 0 && duplicates.last?["assessments"]?.integer == 1,"last employed manager wins club mapping")
        let doomed=try edit(base){w in
            w["fixtures"] = .array([fixture(2,3),fixture(1,3)])
            var tables=w["tables"]!.array!;for i in [1,2] {var t=tables[i].object!;t["rank"] = .integer(6);tables[i] = .object(t)};w["tables"] = .array(tables)
            for i in [1,2] {ai(&w,key:i){$0["confidence"] = .integer(0);$0["poor_run"] = .integer(1);$0["patience"] = .integer(40)}}
        }
        let dismissed=try run(doomed),preferred=try run(doomed,preferred:2)
        try check(row(dismissed,1)["status"] == .string("dismissed") && row(dismissed,2)["status"] == .string("dismissed"),"multiple dismissals")
        try check(dismissed.state["living"]!["vacancies"]!.array!.map{$0["club_key"]!} == [.integer(1),.integer(2)],"numeric candidate order")
        try check(preferred.state["living"]!["vacancies"]!.array!.map{$0["club_key"]!} == [.integer(2),.integer(1)],"preferred candidate first")
        try check(dismissed.state["living"]?["manager_news"]?.array?.count == 2,"dismissal news emitted")
        try check(dismissed.state["living"]?["world_history"]?.array?.count == 2,"dismissal history emitted")
        try check(dismissed.state["living"]?["unemployed_managers"]?.array?.count == 23,"dismissed copies added to real pool")
        let duplicatePool=try edit(doomed){w in living(&w){l in var pool=l["unemployed_managers"]!.array!;pool.append(l["ai_managers"]!.array![0]);l["unemployed_managers"] = .array(pool)}}
        try check(try run(duplicatePool).state["living"]?["unemployed_managers"]?.array?.count == 23,"existing dismissed manager ID not copied twice")
        let orderedForm=try edit(loss){w in w["fixtures"] = .array([fixture(1,2),fixture(1,2,.integer(2),.integer(0),date:"2027-01-01"),fixture(1,2,.integer(2),.integer(0),date:"2020-01-01"),fixture(1,2,.integer(2),.integer(0)),fixture(1,2,.integer(2),.integer(0)),fixture(1,2,.integer(2),.integer(0))])}
        let goodForm=try run(orderedForm)
        try check(row(goodForm,1)["confidence"]?.integer == 62,"last five original rows win over chronological sorting")
        try check(row(goodForm,1)["poor_run"]?.integer == 0,"good form clears poor-run counter")
        let clamped=try edit(orderedForm){w in ai(&w,key:1){$0["confidence"] = .integer(100)}}
        try check(row(try run(clamped),1)["confidence"]?.integer == 100,"confidence upper clamp")
        let lowPlayed=try edit(doomed){w in var ts=w["tables"]!.array!;for i in [1,2] {var t=ts[i].object!;t["played"] = .integer(1);ts[i] = .object(t)};w["tables"] = .array(ts)}
        try check(row(try run(lowPlayed),1)["status"] == .string("employed"),"appointment grace prevents dismissal")
        let progressInput=try edit(dismissed){w in w["fixtures"] = .array([]);living(&w){l in l["vacancies"] = .array(l["vacancies"]!.array!.map{v in var o=v.object!;o["age"] = .integer(2);return .object(o)})}}
        let appointed=try run(progressInput)
        try check(appointed.state["living"]?["vacancies"]?.array == [],"age three fills and removes vacancies")
        try check(row(appointed,1)["status"] == .string("employed") && row(appointed,1)["confidence"]?.integer == 62,"real pool appointment fields")
        try check(row(appointed,1)["manager_id"] != row(dismissed,1)["manager_id"],"replacement differs from dismissed manager")
        try check(appointed.state["living"]?["manager_news"]?.array?.last?["type"] == .string("appointment"),"appointment news")
        let retained=try edit(doomed){w in living(&w){l in l["manager_news"] = .array(Array(repeating:.object(["type":.string("old")]),count:25));l["world_history"] = .array(Array(repeating:.object(["event":.string("old")]),count:205))}}
        let capped=try run(retained);try check(capped.state["living"]?["manager_news"]?.array?.count == 20,"news retained at twenty");try check(capped.state["living"]?["world_history"]?.array?.count == 200,"history retained at two hundred")
        let offerInput=try edit(base){w in
            var c=w["calendar"]!.object!;c["tick"] = .integer(8);w["calendar"] = .object(c)
            manager(&w){m in m["reputation_scores"] = .object(["results":.integer(100),"transfers":.integer(100),"development":.integer(100),"infrastructure":.integer(100)])}
        }
        let offer=try run(offerInput),approaches=offer.state["living"]!["job_search"]!["approaches"]!.array!
        try check(approaches.count == 1 && approaches[0]["club_name"] == .string(wName(1)),"eligible approach picks strongest then name")
        try check(approaches[0]["approach_id"] == .string("approach-"+LocalLivingCareer.hash("314159|1|\(wName(1))|0",count:20)),"approach identity uses preappend count")
        try check(offer.state["living"]?["job_search"]?["last_approach_tick"]?.integer == 8,"approach tick updated")
        try check(try run(offer).state["living"]?["job_search"]?["approaches"] == .array(approaches),"pending approach blocks another")
        for mode in ["decline","recent","few-matches","cooldown","low-score"] {
            let blocked=try edit(offerInput){w in
                switch mode {
                case "decline":search(&w){$0["not_considering_moves_season"] = .integer(1)}
                case "recent":manager(&w){$0["employment_history"] = .array((1..<6).map{.object(["club_name":.string(wName($0)),"from_season":.integer(1),"to_season":.integer(1)])})}
                case "few-matches":var rows=w["tables"]!.array!;var r=rows[0].object!;r["played"] = .integer(7);rows[0] = .object(r);w["tables"] = .array(rows)
                case "cooldown":search(&w){$0["last_approach_tick"] = .integer(1)}
                default:manager(&w){$0["reputation_scores"] = .object([:])}
                }
            }
            try check(try run(blocked).state["living"]?["job_search"]?["approaches"]?.array == [],"approach guard \(mode)")
        }
        let tenOffers=try edit(offerInput){w in search(&w){s in s["approaches"] = .array((0..<10).map{.object(["approach_id":.string("old-\($0)"),"club_name":.string("Archived Club \($0)"),"season":.integer(0),"status":.string("rejected")])})}}
        let retainedOffers=try run(tenOffers).state["living"]!["job_search"]!["approaches"]!.array!
        try check(retainedOffers.count == 10 && retainedOffers.first?["approach_id"] == .string("old-1"),"approach retention removes oldest")
        try check(retainedOffers.last?["approach_id"] == .string("approach-"+LocalLivingCareer.hash("314159|1|\(wName(1))|10",count:20)),"retained approach ID still uses full preappend count")
        let tied=try edit(offerInput){w in var cs=w["clubs"]!.array!;for i in 1..<cs.count {var c=cs[i].object!;c["strength"] = .integer(150);cs[i] = .object(c)};w["clubs"] = .array(cs)}
        let alphabetical=names.dropFirst().sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)}.first!
        try check(try run(tied).state["living"]?["job_search"]?["approaches"]?.array?.first?["club_name"] == .string(alphabetical),"approach equal strength name ordering")
        let unemployed=try edit(base){w in
            var cs=w["clubs"]!.array!;var recoveryClub=cs[5].object!;recoveryClub["division"] = .string("League Two");cs[5] = .object(recoveryClub);w["clubs"] = .array(cs)
            var ds=w["divisions"]!.array!;var premier=ds[0].object!;premier["clubs"] = .array((0..<5).map{.integer(Int64($0))});ds[0] = .object(premier);ds.append(.object(["name":.string("League Two"),"country":.string("England"),"clubs":.array([.integer(5)])]));w["divisions"] = .array(ds)
            manager(&w){$0["status"] = .string("unemployed");$0["reputation_scores"] = .object(["results":.integer(100),"transfers":.integer(100),"development":.integer(100),"infrastructure":.integer(100)])};search(&w){$0["recovery_club_name"] = .string(wName(5))};living(&w){$0["vacancies"] = .array([.object(["club_key":.integer(5),"club_name":.string(wName(5)),"manager_index":.integer(4),"age":.integer(2),"status":.string("open")])])}}
        var recoveryNormalization=LocalLivingCareer(world:unemployed,catalogue:catalogue);try recoveryNormalization.ensure()
        try check(try recoveryNormalization.snapshot().state["living"]?["job_search"]?["recovery_club_name"] == .string(wName(5)),"eligible labelled recovery survives genuine normalization")
        let recovery=try run(unemployed)
        try check(recovery.state["living"]?["vacancies"]?.array?.first?["age"]?.integer == 2,"unemployed designated recovery vacancy protected")
        try check(recovery.state["living"]?["job_search"]?["approaches"]?.array?.first?["club_name"] == .string(wName(5)),"unemployed approach restricted to actual vacancy")
        for key in ["fixtures","clubs","players","divisions"] {try failure(.malformedWorld,edit(base){$0[key] = .null},catalogue)}
        try failure(.unsupportedWorldShape,edit(base){$0["tables"] = .object([:])},catalogue)
        try failure(.unsupportedWorldShape,edit(base){$0["tables"] = .array(Array($0["tables"]!.array!.prefix(1)))},catalogue)
        try failure(.arithmeticOverflow,edit(base){w in var c=w["calendar"]!.object!;c["tick"] = .integer(Int64.max);w["calendar"] = .object(c)},catalogue)
        try failure(.unsupportedWorldShape,edit(base){w in ai(&w,key:1){$0["confidence"] = .bool(true)}},catalogue)
        for (section,field,value) in [("manager","reputation_scores",V.integer(1)),("manager","employment_history",V.array([.integer(1)])),("job_search","approaches",V.array([.bool(false)])),("youth","trialists",V.array([.null]))] {
            try failure(.unsupportedWorldShape,edit(base){w in living(&w){l in var node=l[section]!.object!;node[field]=value;l[section] = .object(node)}},catalogue)
        }
        for key in ["fixtures","tables","economy","players"] {try check(assessed.state[key] == loss.state[key],"assessment does not change \(key)")}
        print("PASS \(checks) native AI assessment unit checks; measured PHP parity PENDING explicit user approval")
    }
}
