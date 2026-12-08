import Foundation

@main struct AftermathHelperTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ condition: @autoclosure () throws -> Bool, _ label: String) throws {
        guard try condition() else { throw Failure.failed(label) }; checks += 1
    }
    static func rejects(_ label: String, _ work: () throws -> Void) throws {
        do { try work() } catch { checks += 1; return }; throw Failure.failed("accepted: "+label)
    }
    static func main() {
        do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func run() throws {
        let args = CommandLine.arguments
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))
        let countriesData = try Data(contentsOf:URL(fileURLWithPath:args[2])), catalogue = try LocalCountryCatalogue(data:countriesData)
        let fixtureData = try Data(contentsOf:URL(fileURLWithPath:args[3]))
        try check(GameDataBundle.hash(fixtureData) == "4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7", "exact corrected actual PHP D capture")
        let oracle = try LocalJSONValue.decode(fixtureData,maximumBytes:67_108_864)
        try check(oracle["schema_version"]?.integer == 1,"actual oracle schema")
        try check(oracle["oracle"]?["commit"]?.string == "3bb0dc5576841afe3cd68cf4910514b552dc1c67","source revision")
        try check(.array(catalogue.countries.map(\.jsonValue)) == oracle["country_catalogue"]?["ordered_countries"],"complete actual PHP/ICU ordered catalogue")
        try check(GameDataBundle.hash(countriesData) == oracle["country_catalogue"]?["canonical_sha256"]?.string,"exact catalogue source bytes")
        try check(catalogue.playableNames == ["England","Europe"],"source playable names")
        try check(catalogue.names(forCodes:["ENG","not-a-code","EUR","ENG"]) == ["England","Europe","England"],"code lookup preserves order/duplicates and omits unknown")
        var corrupt = countriesData; corrupt[0] ^= 1
        try rejects("corrupt country data") { _ = try LocalCountryCatalogue(data:corrupt) }
        try rejects("truncated country data") { _ = try LocalCountryCatalogue(data:countriesData.dropLast()) }
        try rejects("non-file country URL") { _ = try LocalCountryCatalogue(fileURL:URL(string:"https://invalid.example/countries")!) }
        var worlds: [String:LocalWorldState] = [:]
        for record in oracle["cases"]!.array! {
            let input = record["input"]!, id = record["id"]!.string!
            var overrides: [String:LocalJSONValue] = [:]
            for entry in input["metadata_overrides"]?.array ?? [] { overrides[entry["target_id"]!.string!] = entry["payload"]! }
            let generated = try LocalWorldFactory(bundle:bundle).create(baseSeed:input["base_seed"]!.integer!,humanClubName:input["human_club_name"]!.string!,country:input["country"]!.string!,clubOverrides:overrides)
            try check(GameDataBundle.hash(generated.state.encoded()) == record["base_world_sha256"]!.string!,"fresh Swift base \(id)")
            var state = generated.state.object!, players = state["players"]!.array!
            for mutation in record["declared_mutations"]!.array! {
                let key = mutation["player_key"]!.integer!, index = players.firstIndex { $0["player_key"]?.integer == key }!
                var player = players[index].object!, contract = player["contract"]!.object!
                contract["expires_tick"] = mutation["contract_expires_tick"]!; player["contract"] = .object(contract); players[index] = .object(player)
            }
            state["players"] = .array(players)
            let before = try LocalWorldState(state:.object(state))
            try check(GameDataBundle.hash(before.state.encoded()) == record["pre_world_sha256"]!.string!,"actual declared preworld \(id)")
            worlds[id] = before
        }
        var helpers = 0, derived = 0, growthChanges = 0
        for helper in oracle["helper_cases"]!.array! {
            let id = helper["id"]!.string!, kind = helper["kind"]!.string!, input = helper["input"]!, expected = helper["expected"]!
            let original: LocalWorldState
            if let value = input["world"] { original = try LocalWorldState(state:value); derived += 1 }
            else { original = worlds[input["case_id"]!.string!]! }
            let originalBytes = try original.encoded(), beforePlayers = original.state["players"]!.array!
            let after: LocalWorldState, returned: LocalJSONValue
            switch kind {
            case "contract_clock":
                var world = original; let tick = try LocalContractClock.advance(&world); after = world; returned = .integer(Int64(tick))
            case "contract_ensure":after = try LocalContractClock.ensure(original); returned = .null
            case "u18_development":after = try LocalPostMatchDevelopment.apply(original,result:input["result_projection"]!,friendly:input["friendly"] == .bool(true)); returned = .null
            case "fitness":
                let starting = (input["starting"] ?? input["selection"]?["starting"])!.array!.map { Int($0.integer!) }
                after = try LocalPlayerFitness.settle(original,clubKey:Int(input["club_key"]!.integer!),starting:starting,result:input["result_projection"]!,side:input["side"]!.string!); returned = .null
            default:throw Failure.failed("unsupported actual helper kind "+kind)
            }
            try check(returned == expected["return_value"],"actual return \(id)")
            if let calendar = expected["calendar"] { try check(after.state["calendar"] == calendar,"actual clock/calendar \(id)") }
            let afterPlayers = after.state["players"]!.array!
            try check(afterPlayers.count == beforePlayers.count,"player order/size retained \(id)")
            let changes = zip(beforePlayers,afterPlayers).compactMap { $0 == $1 ? nil : $1 }
            try check(.array(changes) == expected["changed_players"],"every changed player field \(id)")
            try check(GameDataBundle.hash(LocalJSONValue.object(["players":after.state["players"]!]).encoded()) == expected["players_sha256"]!.string!,"all players canonical hash \(id)")
            if let world = expected["world"] { try check(after.state == world,"entire derived helper state \(id)") }
            try check(try original.encoded() == originalBytes,"source input unchanged \(id)")
            if kind == "u18_development" { growthChanges += changes.count }
            helpers += 1
            FileHandle.standardOutput.write(Data("PASS actual PHP aftermath helper \(id)\n".utf8))
        }
        try check(helpers >= 13 && derived >= 4 && growthChanges > 0,"meaningful actual growth/legacy/injury helper controls")
        print("PASS \(checks) local aftermath helper checks; full Living/weekly/offline playable remain next")
    }
}
