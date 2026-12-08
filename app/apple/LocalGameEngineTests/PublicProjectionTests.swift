import Foundation

@main struct PublicProjectionTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ label: String) throws { guard try value() else { throw Failure.failed(label) }; checks += 1 }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        switch (actual,expected) {
        case let (.object(a),.object(b)):
            try check(Set(a.keys) == Set(b.keys),"keys \(path) actual-only \(Set(a.keys).subtracting(b.keys).sorted()) expected-only \(Set(b.keys).subtracting(a.keys).sorted())")
            for key in b.keys.sorted() { try compare(a[key]!,b[key]!,path+"."+key) }
        case let (.array(a),.array(b)):
            try check(a.count == b.count,"count \(path): \(a.count) != \(b.count)")
            for i in b.indices { try compare(a[i],b[i],path+"[\(i)]") }
        default:try check(actual == expected,"value \(path): \(actual) != \(expected)")
        }
    }
    static func main() { do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let a = CommandLine.arguments, bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:a[1])), catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:a[2]))
        let data = try Data(contentsOf:URL(fileURLWithPath:a[3]))
        try check(a[4].count == 64 && GameDataBundle.hash(data) == a[4],"exact reviewed actual public projection capture")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:134_217_728)
        try check(oracle["schema_version"] == .integer(1),"actual projection fixture schema")
        var cases = 0
        for row in oracle["cases"]!.array! {
            let id = row["id"]!.string!, input = row["input"]!["world"]!, world = try LocalWorldState(state:input), bytes = try world.encoded(), expected = row["expected"]!
            try check(GameDataBundle.hash(world.state.encoded()) == row["loaded_world_sha256"]!.string!,"actual SnapshotCodec-loaded private input \(id)")
            let football = try LocalPublicViews.football(world:world,catalogue:catalogue)
            try compare(football,expected["football"]!,id+".football")
            try check(world.encoded() == bytes,"football projection does not save/normalize original")
            let economy = try LocalPublicViews.economy(world:world)
            try compare(economy,expected["economy"]!,id+".economy")
            try check(world.encoded() == bytes,"economy normalization is copied, no weekly tick/save")
            let living = try LocalPublicViews.living(world:world,catalogue:catalogue)
            try compare(living,expected["living"]!,id+".living")
            try check(world.encoded() == bytes,"Living ensure normalizes copy, never save")
            for (family,value) in [("football",football),("economy",economy),("living",living)] {
                guard let hash = row["canonical_hashes"]?[family]?.string else { throw Failure.failed("missing actual canonical hash") }; try check(GameDataBundle.hash(value.encoded()) == hash,"exact actual \(family) canonical \(id)")
            }
            try check(Set(football.object!.keys) == ["club","squad","divisions","fixtures","calendar"],"five actual DATA envelopes")
            try check(economy["club_directory"]?.array?.count == world.state["clubs"]?.array?.count,"complete real club directory")
            let players = (economy["market"]?.array?.count ?? 0)+(economy["squad_contracts"]?.array?.count ?? 0)+(economy["youth_players"]?.array?.count ?? 0)
            try check(players == world.state["players"]?.array?.count,"full actual economy player model, no partial cast")
            for trial in living["youth"]!["trialists"]!.array! {
                for key in ["ability","attributes","assessment_seed","skill","skill_variant","potential","development_profile","talent_tag"] { try check(trial[key] == nil,"private trial field stripped \(key)") }
                try check(trial["skills"]?.object?.count == 22,"actual public trial skills")
            }
            for key in ["chairman_profile","appointment_grace_matches","season_grace_through_match"] { try check(living["board"]?[key] == nil,"private board field stripped \(key)") }
            let fixtures = football["fixtures"]!["fixtures"]!.array!
            for pair in zip(fixtures,fixtures.dropFirst()) { let l = pair.0["date"]!.string!, r = pair.1["date"]!.string!; try check(l < r || (l == r && pair.0["fixture_index"]!.integer! < pair.1["fixture_index"]!.integer!),"source public date/index sort") }
            cases += 1; FileHandle.standardOutput.write(Data("PASS actual public projections \(id)\n".utf8))
        }
        try check(cases == 9,"all nine actual contexts")
        let fresh = try LocalWorldFactory(bundle:bundle).create(baseSeed:11927,humanClubName:"Native Projection FC")
        var fields = fresh.state.object!; fields["private_top_marker"] = .integer(Int64.min); let unseen = try LocalWorldState(state:.object(fields)), before = try unseen.encoded()
        let football = try LocalPublicViews.football(world:unseen,catalogue:catalogue), economy = try LocalPublicViews.economy(world:unseen), living = try LocalPublicViews.living(world:unseen,catalogue:catalogue)
        try check(unseen.encoded() == before,"new seed private state remains exact")
        for value in [football,economy,living] { try check(value["private_top_marker"] == nil && value["world"] == nil,"no raw private world as public model") }
        try check(economy["club_directory"]?.array?.count == 176,"unseen actual generated catalogue")
        print("PASS \(checks) public projection checks, \(cases) actual source contexts; copy-only views and new-seed control")
    }
}
