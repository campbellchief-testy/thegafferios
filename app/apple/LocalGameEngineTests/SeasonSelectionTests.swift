import Foundation

@main struct SeasonSelectionTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ label: String) throws {
        guard try value() else { throw Failure.failed(label) }; checks += 1
    }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        switch (actual,expected) {
        case (.object(let a),.object(let b)):
            try check(Set(a.keys) == Set(b.keys),path+" keys")
            for key in b.keys.sorted() { try compare(a[key]!,b[key]!,path+"."+key) }
        case (.array(let a),.array(let b)):
            try check(a.count == b.count,path+" count")
            for i in b.indices { try compare(a[i],b[i],path+"[\(i)]") }
        default:try check(actual == expected,path)
        }
    }
    static func mutate(_ value: LocalJSONValue, path: ArraySlice<LocalJSONValue>, change: LocalJSONValue) throws -> LocalJSONValue {
        guard let first = path.first else { return change["value"]! }
        if let index = first.integer, var rows = value.array {
            guard rows.indices.contains(Int(index)) else { throw Failure.failed("mutation index") }
            if path.count == 1 && change["remove"] == .bool(true) { rows.remove(at:Int(index)) }
            else { rows[Int(index)] = try mutate(rows[Int(index)],path:path.dropFirst(),change:change) }
            return .array(rows)
        }
        guard let key = first.string, var object = value.object else { throw Failure.failed("mutation object") }
        if path.count == 1 {
            if change["remove"] == .bool(true) { object.removeValue(forKey:key) } else { object[key] = change["value"]! }
        } else { guard let child = object[key] else { throw Failure.failed("mutation missing path") }; object[key] = try mutate(child,path:path.dropFirst(),change:change) }
        return .object(object)
    }
    static func main() {
        do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func run() throws {
        let args = CommandLine.arguments, bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))
        let data = try Data(contentsOf:URL(fileURLWithPath:args[2]))
        try check(GameDataBundle.hash(data) == "0db933be2f125ec494ecb16a466fed94e4d341bc16b311c1f9877b80412b0a51","actual source fixture hash")
        let fixture = try LocalJSONValue.decode(data,maximumBytes:100_663_296)
        try check(fixture["oracle"]?["commit"]?.string == "3bb0dc5576841afe3cd68cf4910514b552dc1c67","actual source revision")
        var cases = 0, rejections = 0, emergencyCount = 0
        for record in fixture["cases"]!.array! {
            guard let steps = record["steps"]?.array, steps.allSatisfy({$0["operation"]?.string == "selection"}) else { continue }
            let input = record["input"]!, config = input["factory_input"]!
            let generated = try LocalWorldFactory(bundle:bundle).create(baseSeed:config["base_seed"]!.integer!,humanClubName:config["human_club_name"]!.string!,country:config["country"]!.string!)
            var raw = generated.state
            for mutation in input["declared_mutations"]!.array! { raw = try mutate(raw,path:mutation["path"]!.array![...],change:mutation) }
            var world = try LocalWorldState(state:raw)
            try check(GameDataBundle.hash(world.state.encoded()) == record["pre_world_sha256"]!.string!,"preworld \(record["id"]!.string!)")
            for step in steps {
                let key = Int(step["arguments"]!["club_key"]!.integer!), before = world
                if step["error_class"]?.string == "DomainException" {
                    do { _ = try LocalSeasonSelection.selection(world:&world,clubKey:key); throw Failure.failed("human rejection absent") }
                    catch LocalSeasonSelection.Failure.insufficientHumanSquad { rejections += 1 }
                    try check(world == before,"rejected human input unchanged")
                } else {
                    let result = try LocalSeasonSelection.selection(world:&world,clubKey:key)
                    try compare(result,step["expected_return"]!,"selection")
                    try check(Set(result.object!.keys) == ["starting","bench","formation","mentality","tactics","individual_tactics"],"six exact source fields")
                    emergencyCount += world.state["players"]!.array!.count-before.state["players"]!.array!.count
                }
                try compare(world.state,step["expected_world"]!,"world")
                try check(GameDataBundle.hash(world.state.encoded()) == step["canonical_sha256"]!.string!,"whole world canonical hash")
            }
            cases += 1
        }
        try check(cases == 8,"all eight actual selector scenarios")
        try check(rejections == 1,"one actual human rejection")
        try check(emergencyCount == 13,"actual emergency player append count")
        print("PASS local season selection: \(checks) checks, \(cases) cases, \(emergencyCount) source-identical emergency players")
    }
}
