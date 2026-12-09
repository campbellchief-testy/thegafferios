import Foundation
import Darwin

@main struct NextFriendlyTests {
    static var checks = 0
    enum TestFailure: Error { case failed(String) }
    static func check(_ value: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try value() else { throw TestFailure.failed(message) }; checks += 1
    }
    static func compare(_ a: LocalJSONValue, _ b: LocalJSONValue, _ path: String) throws {
        switch (a,b) {
        case let (.object(x),.object(y)):
            try check(Set(x.keys) == Set(y.keys),"keys \(path): actual-only \(Set(x.keys).subtracting(y.keys).sorted()), expected-only \(Set(y.keys).subtracting(x.keys).sorted())")
            for k in y.keys.sorted() { try compare(x[k]!,y[k]!,path+"."+k) }
        case let (.array(x),.array(y)):
            try check(x.count == y.count,"count \(path): \(x.count) != \(y.count)")
            for i in y.indices { try compare(x[i],y[i],path+"[\(i)]") }
        default: try check(a == b,"value \(path): \(a) != \(b)")
        }
    }
    static func hash(_ v: LocalJSONValue) throws -> String { GameDataBundle.hash(try v.encoded()) }
    static func selection(_ v: LocalJSONValue) -> LocalMatchSelection {
        let x = v.object!; var individual: [Int:[String:String]] = [:]
        for (k,t) in x["individual_tactics"]?.object ?? [:] { individual[Int(k)!] = t.object!.compactMapValues(\.string) }
        return LocalMatchSelection(starting:x["starting"]!.array!.map{Int($0.integer!)},bench:x["bench"]!.array!.map{Int($0.integer!)},formation:x["formation"]!.string!,mentality:x.matchString("mentality",default:"balanced"),tactics:(x["tactics"]?.object ?? [:]).compactMapValues(\.string),individualTactics:individual,plannedSubstitutions:x["planned_substitutions"]?.array ?? [])
    }
    static func prefix(_ world: LocalWorldState, _ expected: LocalJSONValue, _ label: String) throws {
        let c = world.state["calendar"]!, results = c["friendly_results"]!.array!, reports = c["friendly_match_reports"]?.array ?? []
        try check(results.count == expected.array!.count && reports.count == results.count,"prefix lengths \(label)")
        for row in expected.array! {
            let i = Int(row["slot"]!.integer!)
            try check(hash(results[i]) == row["result_sha256"]!.string!,"original result bytes \(label).\(i)")
            try check(hash(reports[i]) == row["report_sha256"]!.string!,"original report bytes \(label).\(i)")
        }
    }
    static func choice(_ action: LocalJSONValue, world: LocalWorldState, catalogue: LocalCountryCatalogue) throws -> LocalWorldState {
        let args = action["arguments"]!
        switch action["operation"]!.string! {
        case "retain-trialist": return try LocalAcademyDecisions.continueTrial(world:world,trialistKey:args["trialist_key"]!.string!,catalogue:catalogue)
        case "release-trialist": return try LocalAcademyDecisions.releaseTrial(world:world,trialistKey:args["trialist_key"]!.string!,catalogue:catalogue)
        case "release-expired": return try LocalContractDecisions.releaseExpired(world:world,playerKey:Int(args["player_key"]!.integer!))
        case "keep-offers-open": return try LocalOfferReview.keepOpen(world:world,offerKeys:args["offer_keys"]!.array!.map{$0.string!})
        default: throw TestFailure.failed("unsupported captured choice operation")
        }
    }
    static func rejects(_ world: LocalWorldState, index: Int, expected: LocalNextFriendly.Failure, catalogue: LocalCountryCatalogue, label: String) throws {
        let before = try world.encoded()
        do { _ = try LocalNextFriendly.play(world:world,fixtureIndex:index,catalogue:catalogue); throw TestFailure.failed("accepted \(label)") }
        catch let failure as LocalNextFriendly.Failure { try check(failure == expected,"wrong failure \(label): \(failure)") }
        try check(world.encoded() == before,"rejected input unchanged \(label)")
    }
    static func guards(_ world: LocalWorldState, index: Int, catalogue: LocalCountryCatalogue) throws {
        for invalid in [-5,-4,0,1,Int.min,Int.max] { try rejects(world,index:invalid,expected:.unsupportedFixture,catalogue:catalogue,label:"bounded index \(invalid)") }
        let mutations: [(String, (inout [String:LocalJSONValue], inout [String:LocalJSONValue]) -> Void, LocalNextFriendly.Failure)] = [
            ("sparse results",{_,c in c["friendly_results"] = .object(["0":c["friendly_results"]!.array![0]])},.malformedWorld),
            ("missing report",{_,c in c["friendly_match_reports"] = .array([])},.inconsistentHistory),
            ("report date",{_,c in var a=c["friendly_match_reports"]!.array!,r=a[0].object!;r["fixture_date"] = .string("2026-07-12");a[0] = .object(r);c["friendly_match_reports"] = .array(a)},.inconsistentHistory),
            ("report score",{_,c in var a=c["friendly_match_reports"]!.array!,r=a[0].object!;r["home_goals"] = .integer(999);a[0] = .object(r);c["friendly_match_reports"] = .array(a)},.inconsistentHistory),
            ("report index",{_,c in var a=c["friendly_match_reports"]!.array!,r=a[0].object!;r["fixture_index"] = .integer(-3);a[0] = .object(r);c["friendly_match_reports"] = .array(a)},.inconsistentHistory),
            ("wrong live side",{_,c in var a=c["friendly_match_reports"]!.array!,r=a[0].object!,l=r["live_management"]!.object!;l["side"] = .string("away");r["live_management"] = .object(l);a[0] = .object(r);c["friendly_match_reports"] = .array(a)},.inconsistentHistory),
            ("bool score",{_,c in var a=c["friendly_results"]!.array!,r=a[0].object!;r["home_goals"] = .bool(true);a[0] = .object(r);c["friendly_results"] = .array(a)},.inconsistentHistory),
            ("wrong result side",{_,c in var a=c["friendly_results"]!.array!,r=a[0].object!;r["home_club_key"] = r["away_club_key"];a[0] = .object(r);c["friendly_results"] = .array(a)},.inconsistentHistory),
            ("invalid opponent",{_,c in var a=c["friendly_opponents"]!.array!;a[1] = .integer(-1);c["friendly_opponents"] = .array(a)},.malformedWorld),
            ("bool tick",{_,c in c["tick"] = .bool(true)},.unsupportedCareerStage),
            ("late season",{_,c in c["season"] = .integer(2)},.unsupportedCareerStage),
            ("summer training",{_,c in c["stage"] = .string("preseason-weeks")},.unsupportedCareerStage),
            ("missing competitions",{s,_ in s["cups"] = .null},.unpreparedCompetitions)
        ]
        for (label,change,failure) in mutations {
            var s=world.state.object!,c=s["calendar"]!.object!;change(&s,&c);s["calendar"] = .object(c)
            try rejects(try LocalWorldState(state:.object(s)),index:index,expected:failure,catalogue:catalogue,label:label)
        }
        if index < -1 { try rejects(world,index:index+1,expected:.unsupportedCareerStage,catalogue:catalogue,label:"out of order") }
    }
    static func repeatSameInput(_ input: LocalWorldState, index: Int, selected: LocalMatchSelection, first: LocalNextFriendlyResult, catalogue: LocalCountryCatalogue) throws {
        let bytes = try input.encoded()
        let second = try LocalNextFriendly.play(world:input,fixtureIndex:index,selection:selected,catalogue:catalogue)
        try compare(second.world.state,first.world.state,"deterministic.world")
        try compare(second.report,first.report,"deterministic.public")
        try compare(second.compact,first.compact,"deterministic.compact")
        try compare(second.fixture,first.fixture,"deterministic.fixture")
        try check(second.matchSeed == first.matchSeed,"deterministic native seed")
        try check(input.encoded() == bytes,"deterministic repeated input unchanged")
    }
    static func focused(_ c: LocalJSONValue, catalogue: LocalCountryCatalogue) throws {
        // Actual complete PHP pre-second/pre-fourth states, not live app saves or invented intermediates.
        let id = c["id"]!.string!, slot = id == "custom-seed0" ? 1 : 3, rows = c["rounds"]!.array!, row = rows[slot]
        let world = try LocalWorldState(state:rows[slot-1]["choices"]!["expected_world"]!), index = Int(row["fixture_index"]!.integer!), selected = selection(row["selection"]!)
        let before = try world.encoded()
        try check(hash(world.state) == row["before_world_sha256"]!.string!,"focused exact actual preworld")
        try prefix(world,row["retained_prefix_hashes"]!["before"]!,"focused.before")
        print("BEGIN focused \(id) index\(index) actual input/negative guards")
        try guards(world,index:index,catalogue:catalogue)
        let actual = try LocalNextFriendly.play(world:world,fixtureIndex:index,selection:selected,catalogue:catalogue)
        try compare(actual.world.state,row["expected_post_match_world"]!,"focused.world")
        try compare(actual.report,row["expected_public"]!,"focused.public")
        try compare(actual.compact,row["expected_compact"]!,"focused.compact")
        try compare(actual.fixture,row["actual_fixture"]!,"focused.fixture")
        try check(hash(actual.world.state) == row["post_match_sha256"]!.string!,"focused entire world hash")
        try check(hash(actual.report) == row["public_sha256"]!.string!,"focused entire report hash")
        try check(hash(actual.compact) == row["compact_sha256"]!.string!,"focused entire compact hash")
        try check(actual.matchSeed == row["match_seed"]!.integer!,"focused native slot seed")
        try check(actual.compact["live_management"]?["side"] == .string("away"),"focused second/fourth actual human-away")
        try prefix(actual.world,row["retained_prefix_hashes"]!["post_match"]!,"focused.after")
        try rejects(actual.world,index:index,expected:.unsupportedCareerStage,catalogue:catalogue,label:"focused duplicate")
        try check(world.encoded() == before,"focused original input unchanged")
        if slot == 1 {
            print("BEGIN focused same-input deterministic repeat")
            try repeatSameInput(world,index:index,selected:selected,first:actual,catalogue:catalogue)
        }
        print("PASS \(checks) focused typed checks: \(id) actual pre\(slot+1)/expected full world/public/compact/prefix/negatives"+(slot == 1 ? "; deterministic repeat" : ""))
    }
    static func main() { setbuf(stdout,nil); do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let args=CommandLine.arguments,bundle=try GameDataBundle(fileURL:URL(fileURLWithPath:args[1])),catalogue=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        let oracle=try LocalJSONValue.decode(Data(contentsOf:URL(fileURLWithPath:args[3])),maximumBytes:128*1024*1024)
        try check(oracle["source_fixture_sha256"] == .string("a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1"),"exact source fixture pin")
        let c=oracle["case"]!,id=c["id"]!.string!,config=c["input"]!
        if args.dropFirst(4).first == "--focused" { try focused(c,catalogue:catalogue); return }
        try check(config["metadata_overrides"]?.array?.isEmpty == true,"captured no admin overrides")
        print("BEGIN \(id) fresh native world")
        var world=try LocalWorldFactory(bundle:bundle).create(baseSeed:config["base_seed"]!.integer!,humanClubName:config["human_club_name"]!.string!,country:config["country"]!.string!)
        try compare(world.state,c["initial_world"]!,id+".fresh")
        try check(hash(world.state) == c["initial_world_sha256"]!.string!,"native fresh whole world")
        for row in c["rounds"]!.array! {
            let slot=Int(row["slot"]!.integer!),index=Int(row["fixture_index"]!.integer!),label=id+".round\(slot+1)",before=try world.encoded(),priorResults=world.state["calendar"]!["friendly_results"]!.array!,priorReports=world.state["calendar"]!["friendly_match_reports"]?.array ?? []
            print("BEGIN \(label) match and guards")
            try check(index == slot-4,"captured slot/index pair")
            try check(hash(world.state) == row["before_world_sha256"]!.string!,"computed input hash \(label)")
            let selected=selection(row["selection"]!)
            let after:LocalWorldState,report:LocalJSONValue,compact:LocalJSONValue,fixture:LocalJSONValue,seed:Int64
            if slot == 0 {
                let actual=try LocalFirstFriendly.play(world:world,selection:selected,catalogue:catalogue)
                after=actual.world;report=actual.report;compact=actual.compact;fixture=actual.fixture;seed=actual.matchSeed
            } else {
                try guards(world,index:index,catalogue:catalogue)
                let actual=try LocalNextFriendly.play(world:world,fixtureIndex:index,selection:selected,catalogue:catalogue)
                after=actual.world;report=actual.report;compact=actual.compact;fixture=actual.fixture;seed=actual.matchSeed
                if slot == 1 && id == "custom-seed0" { try repeatSameInput(world,index:index,selected:selected,first:actual,catalogue:catalogue) }
                try check(Array(after.state["calendar"]!["friendly_results"]!.array!.prefix(slot)) == priorResults,"retained result prefix \(label)")
                try check(Array(after.state["calendar"]!["friendly_match_reports"]!.array!.prefix(slot)) == priorReports,"retained compact prefix \(label)")
                try check(compact["live_management"]?["side"] == row["human_side"],"actual managed live side \(label)")
                try check(compact["live_management"]?["lineup"] == row["selection"]?["starting"],"human lineup for both sides")
                try rejects(after,index:index,expected:.unsupportedCareerStage,catalogue:catalogue,label:"duplicate \(label)")
            }
            try check(world.encoded() == before,"value input unchanged \(label)")
            try compare(fixture,row["actual_fixture"]!,label+".fixture");try check(seed == row["match_seed"]!.integer!,"native-derived seed \(label)")
            try compare(after.state,row["expected_post_match_world"]!,label+".world");try check(hash(after.state) == row["post_match_sha256"]!.string!,"whole match world hash")
            try compare(report,row["expected_public"]!,label+".public");try check(hash(report) == row["public_sha256"]!.string!,"whole public hash")
            try compare(compact,row["expected_compact"]!,label+".compact");try check(hash(compact) == row["compact_sha256"]!.string!,"whole compact hash")
            try check(compact["frames"] == nil && !(report["frames"]?.array?.isEmpty ?? true),"full replay versus saved compact")
            try check(after.state["cups"] == world.state["cups"] && after.state["european_competitions"] == world.state["european_competitions"],"never repair competitions with a factory reset")
            try prefix(after,row["retained_prefix_hashes"]!["post_match"]!,label+".match")
            world=after
            print("PASS \(label) complete match/public/compact; BEGIN separate weekly")
            let weekly=row["weekly"]!;try check(hash(world.state) == weekly["before_world_sha256"]!.string!,"separate weekly input")
            let finance=try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            try compare(finance,weekly["expected_return"]!,label+".weekly-return");try compare(world.state,weekly["expected_world"]!,label+".weekly-world")
            try check(hash(world.state) == weekly["world_sha256"]!.string!,"separate weekly whole hash")
            try prefix(world,row["retained_prefix_hashes"]!["post_weekly"]!,label+".weekly")
            print("PASS \(label) separate weekly; BEGIN explicit choices")
            let choices=row["choices"]!;try check(hash(world.state) == choices["before_world_sha256"]!.string!,"separate choice phase input")
            for action in choices["actions"]!.array! {
                try check(hash(world.state) == action["before_world_sha256"]!.string!,"explicit choice before")
                world=try choice(action,world:world,catalogue:catalogue)
                try check(hash(world.state) == action["after_world_sha256"]!.string!,"explicit choice after")
            }
            try compare(world.state,choices["expected_world"]!,label+".choices");try check(hash(world.state) == choices["world_sha256"]!.string!,"whole choice phase hash")
            try prefix(world,row["retained_prefix_hashes"]!["post_choices"]!,label+".choices")
            print("PASS \(label) complete match/public/compact + separate weekly + explicit choices")
        }
        try check(hash(world.state) == c["final_world_sha256"]!.string!,"whole final career world")
        try prefix(world,c["final_retained_prefix_hashes"]!,id+".final")
        print("PASS \(checks) exact typed checks: \(id); pure domain only, no app activation")
    }
}
