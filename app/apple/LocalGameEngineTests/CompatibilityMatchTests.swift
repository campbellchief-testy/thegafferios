import Foundation

@main struct CompatibilityMatchTests {
    static var checks = 0
    enum Failure: Error { case failed(String) }
    static func check(_ value: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try value() else { throw Failure.failed(message) }; checks += 1
    }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, path: String) throws {
        switch (actual,expected) {
        case (.object(let a),.object(let e)):
            try check(Set(a.keys) == Set(e.keys),"keys at \(path)")
            for key in e.keys.sorted() { try compare(a[key]!,e[key]!,path:path+"."+key) }
        case (.array(let a),.array(let e)):
            try check(a.count == e.count,"length at \(path)")
            for index in e.indices { try compare(a[index],e[index],path:path+"[\(index)]") }
        default:try check(actual == expected,"value at \(path): \(actual) != \(expected)")
        }
    }
    static func strings(_ value: LocalJSONValue?) throws -> [String:String] {
        try (value?.object ?? [:]).mapValues { guard let result = $0.string else { throw Failure.failed("invalid source string map") }; return result }
    }
    static func selection(_ value: LocalJSONValue) throws -> LocalMatchSelection {
        var personal: [Int:[String:String]] = [:]
        for (key,fields) in value["individual_tactics"]?.object ?? [:] { personal[Int(key)!] = try strings(fields) }
        return LocalMatchSelection(starting:value["starting"]!.array!.map { Int($0.integer!) },bench:value["bench"]!.array!.map { Int($0.integer!) },formation:value["formation"]!.string!,mentality:value["mentality"]?.string ?? "balanced",tactics:try strings(value["tactics"]),individualTactics:personal,plannedSubstitutions:value["planned_substitutions"]?.array ?? [],userControlled:value["user_controlled"] == .bool(true),compactFrames:value["compact_frames"] == .bool(true))
    }
    static func main() {
        do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func run() throws {
        let args = CommandLine.arguments, bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))
        let data = try Data(contentsOf:URL(fileURLWithPath:args[2]))
        try check(GameDataBundle.hash(data) == "df2bd09e710a30eb44897cc2508e394c98ed44190f440ccd712df1c2310c0928","actual PHP complete kernel capture")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:134_217_728)
        var worlds: [String:LocalWorldState] = [:]
        for record in oracle["worlds"]!.array! {
            let input = record["input"]!, id = record["id"]!.string!
            var overrides: [String:LocalJSONValue] = [:]
            for entry in input["metadata_overrides"]?.array ?? [] { overrides[entry["target_id"]!.string!] = entry["payload"]! }
            let world = try LocalWorldFactory(bundle:bundle).create(baseSeed:input["base_seed"]!.integer!,humanClubName:input["human_club_name"]!.string!,country:input["country"]!.string!,clubOverrides:overrides)
            try check(GameDataBundle.hash(world.state.encoded()) == record["canonical_sha256"]!.string!,"fresh world \(id)")
            worlds[id] = world
        }
        var inputs: [(LocalWorldState,Int,Int,LocalMatchSelection,LocalMatchSelection)] = []
        for test in oracle["cases"]!.array! {
            let id = test["id"]!.string!, world = worlds[test["world_id"]!.string!]!, homeClub = Int(test["home_club_key"]!.integer!), awayClub = Int(test["away_club_key"]!.integer!)
            let home = try selection(test["home_selection"]!), away = try selection(test["away_selection"]!)
            let seed = test["match_seed"]!.integer!, knockout = test["knockout"] == .bool(true)
            let context = test["two_leg_context"]?.object.map { LocalTwoLegContext(firstLegHome:$0.matchInt("first_leg_home"),firstLegAway:$0.matchInt("first_leg_away")) }
            let before = try world.encoded()
            let actual = try LocalCompatibilityMatch.play(world:world,homeClubKey:homeClub,awayClubKey:awayClub,home:home,away:away,seed:seed,knockout:knockout,twoLegContext:context)
            try compare(actual,test["expected_compatibility"]!,path:id)
            try check(GameDataBundle.hash(actual.encoded()) == test["compatibility_sha256"]!.string!,"complete actual PHP compatibility hash \(id)")
            try check(try world.encoded() == before,"kernel does not mutate world \(id)")
            inputs.append((world,homeClub,awayClub,home,away))
            FileHandle.standardOutput.write(Data("PASS complete PHP compatibility \(id)\n".utf8))
        }
        try check(inputs.count == 5,"all five complete source outputs")
        let input = inputs[0]
        let fresh = try LocalCompatibilityMatch.play(world:input.0,homeClubKey:input.1,awayClubKey:input.2,home:input.3,away:input.4,seed:48113)
        let repeatResult = try LocalCompatibilityMatch.play(world:input.0,homeClubKey:input.1,awayClubKey:input.2,home:input.3,away:input.4,seed:48113)
        try check(fresh == repeatResult,"unseen seed computes deterministic fresh result")
        let changed = try LocalCompatibilityMatch.play(world:input.0,homeClubKey:input.1,awayClubKey:input.2,home:input.3,away:input.4,seed:48114)
        try check(fresh["timeline"] != changed["timeline"],"unseen seed changes computed actions")
        print("PASS \(checks) compatibility checks; actual SpatialMatchEngine remains next")
    }
}
