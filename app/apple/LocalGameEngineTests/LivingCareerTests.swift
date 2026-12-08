import Foundation

@main struct LivingCareerTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: Bool, _ label: String) throws { guard value else { throw Failure.failed(label) }; checks += 1 }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        checks += 1
        switch (actual,expected) {
        case let (.object(a),.object(b)):
            guard Set(a.keys) == Set(b.keys) else { throw Failure.failed("keys \(path) actual-only \(Set(a.keys).subtracting(b.keys).sorted()) expected-only \(Set(b.keys).subtracting(a.keys).sorted())") }
            for key in b.keys.sorted() { try compare(a[key]!,b[key]!,path+"."+key) }
        case let (.array(a),.array(b)):
            guard a.count == b.count else { throw Failure.failed("array count \(path): \(a.count) != \(b.count)") }
            for i in b.indices { try compare(a[i],b[i],path+"[\(i)]") }
        default:guard actual == expected else { throw Failure.failed("value \(path): \(actual) != \(expected)") }
        }
    }
    static func mutate(_ value: LocalJSONValue, path: ArraySlice<LocalJSONValue>, replacement: LocalJSONValue?, remove: Bool) throws -> LocalJSONValue {
        guard let head = path.first else { return replacement! }
        if let key = head.string, var object = value.object {
            if path.count == 1 && remove { object.removeValue(forKey:key) }
            else { object[key] = try mutate(object[key] ?? .null,path:path.dropFirst(),replacement:replacement,remove:remove) }
            return .object(object)
        }
        if let index = head.integer, var array = value.array { let i = Int(index); guard array.indices.contains(i) else { throw Failure.failed("mutation index") }; if path.count == 1 && remove { array.remove(at:i) } else { array[i] = try mutate(array[i],path:path.dropFirst(),replacement:replacement,remove:remove) }; return .array(array) }
        throw Failure.failed("mutation path")
    }
    static func main() { do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let args = CommandLine.arguments, bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1])), catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        let data = try Data(contentsOf:URL(fileURLWithPath:args[3]))
        try check(GameDataBundle.hash(data) == "0db933be2f125ec494ecb16a466fed94e4d341bc16b311c1f9877b80412b0a51","exact actual PHP component oracle")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:100_663_296)
        try check(oracle["schema_version"] == .integer(1),"oracle schema")
        try check(oracle["country_catalogue"]?["ordered_countries"] == .array(catalogue.countries.map(\.jsonValue)),"actual ordered catalogue")
        var cases = 0, steps = 0
        for record in oracle["cases"]!.array! where record["id"]!.string!.hasPrefix("living-") {
            let id = record["id"]!.string!, input = record["input"]!
            var initial: LocalJSONValue
            if let explicit = input["world"] { try check(input["derived"] == .bool(true),"explicit derived restored input"); initial = explicit }
            else {
                let factory = input["factory_input"]!; var overrides: [String:LocalJSONValue] = [:]
                for row in factory["metadata_overrides"]?.array ?? [] { overrides[row["target_id"]!.string!] = row["payload"]! }
                initial = try LocalWorldFactory(bundle:bundle).create(baseSeed:factory["base_seed"]!.integer!,humanClubName:factory["human_club_name"]!.string!,country:factory["country"]!.string!,clubOverrides:overrides).state
                for mutation in input["declared_mutations"]!.array! { initial = try mutate(initial,path:mutation["path"]!.array![...],replacement:mutation["value"],remove:mutation["remove"] == .bool(true)) }
            }
            try check(GameDataBundle.hash(initial.encoded()) == record["pre_world_sha256"]!.string!,"actual input hash \(id)")
            var engine = LocalLivingCareer(world:try LocalWorldState(state:initial),catalogue:catalogue)
            for step in record["steps"]!.array! {
                let operation = step["operation"]!.string!; var returned = LocalJSONValue.null
                switch operation { case "ensure":try engine.ensure(); case "advance_trialists":try engine.advanceTrialistsAfterMatch(); case "clock_advance":returned = .integer(Int64(try engine.advanceClock())); case "process_expired":try engine.processExpiredContracts(); default:throw Failure.failed("unsupported Living operation \(operation)") }
                try check(step["error_class"] == .null,"normal source step")
                try check(returned == step["expected_return"],"actual return \(id).\(operation)")
                let actual = try engine.snapshot().state
                try compare(actual,step["expected_world"]!,id+".\(steps)."+operation)
                try check(GameDataBundle.hash(actual.encoded()) == step["canonical_sha256"]!.string!,"complete canonical state \(id).\(operation)")
                try check(step["float_count"] == .integer(0),"honest source float metadata")
                steps += 1
                print("PASS actual \(id) \(operation) \(steps)")
            }
            cases += 1
        }
        try check(cases == 4 && steps == 11,"all four actual Living cases / eleven ordered steps")
        // Inputs remain value types; unrelated nested state survives fresh and repeated ensure.
        let fresh = try LocalWorldFactory(bundle:bundle).create(baseSeed:78123,humanClubName:"Fresh Native FC")
        var fields = fresh.state.object!; fields["private_future_field"] = .object(["seed":.integer(Int64.min),"nested":.array([.null,.bool(true)])])
        var unseen = LocalLivingCareer(world:try LocalWorldState(state:.object(fields)),catalogue:catalogue)
        try unseen.ensure(); let one = try unseen.snapshot(); try unseen.ensure(); let two = try unseen.snapshot()
        try check(two.state["private_future_field"] == fields["private_future_field"],"unknown field / Int64 preserved")
        try check(one.state["living"]?["youth"] == two.state["living"]?["youth"],"repeated ensure does not re-intake")
        try check(two.state["living"]?["ai_managers"]?.array?.count == 175,"fresh seed real manager coverage")
        try unseen.advanceTrialistsAfterMatch(); let advanced = try unseen.snapshot()
        try check(advanced.state["living"]?["youth"]?["trialists"]?.array?.allSatisfy{$0["review_pending"] == .bool(true) && $0["trial_matches_remaining"] == .integer(3)} == true,"managed trial advancement")
        print("PASS \(checks) actual Living state checks, \(cases) cases, \(steps) ordered steps; fresh seed control")
    }
}
