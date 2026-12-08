import Foundation

@main struct WorldFactoryTests {
    static var checks = 0
    enum Failure: Error { case failed(String) }
    static func check(_ value: @autoclosure () throws -> Bool, _ name: String) throws {
        guard try value() else { throw Failure.failed(name) }; checks += 1
    }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, path: String) throws {
        switch (actual,expected) {
        case (.object(let a),.object(let e)):
            try check(Set(a.keys) == Set(e.keys),"keys at \(path)")
            for key in e.keys.sorted() { try compare(a[key]!,e[key]!,path:path+"."+key) }
        case (.array(let a),.array(let e)):
            try check(a.count == e.count,"length at \(path)")
            for index in e.indices { try compare(a[index],e[index],path:path+"[\(index)]") }
        default: try check(actual == expected,"value at \(path): actual \(actual), expected \(expected)")
        }
    }
    static func main() throws {
        let args = CommandLine.arguments
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))
        let factory = LocalWorldFactory(bundle:bundle)
        let oracleData = try Data(contentsOf:URL(fileURLWithPath:args[2]))
        try check(GameDataBundle.hash(oracleData) == "c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123", "actual PHP complete-world oracle pin")
        let oracle = try LocalJSONValue.decode(oracleData,maximumBytes:67_108_864)
        try check(oracle["schema_version"]?.integer == 1,"oracle schema")
        var successes = 0, failures = 0
        for test in oracle["cases"]!.array! {
            let input = test["input"]!, id = test["id"]!.string!
            let seed = input["base_seed"]!.integer!, name = input["human_club_name"]!.string!, country = input["country"]!.string!
            var overrides: [String:LocalJSONValue] = [:]
            if let entries = input["metadata_overrides"]?.array {
                for entry in entries {
                    guard entry["entity_type"]?.string == "club", let source = entry["target_id"]?.string, let payload = entry["payload"] else { throw Failure.failed("unsupported oracle override") }
                    overrides[source] = payload
                }
            } else if let entries = input["metadata_overrides"]?.object { overrides = entries }
            if let error = test["expected_error"]?.string {
                try check(error == "UnexpectedValueException", "actual non-playable error class")
                do { _ = try factory.create(baseSeed:seed,humanClubName:name,country:country,clubOverrides:overrides) }
                catch LocalWorldFactory.Failure.nonPlayableManagedClub { failures += 1; checks += 1; continue }
                throw Failure.failed("expected non-playable rejection \(id)")
            }
            let actual = try factory.create(baseSeed:seed,humanClubName:name,country:country,clubOverrides:overrides)
            let expected = test["expected_world"]!
            try compare(actual.state,expected,path:id)
            try check(GameDataBundle.hash(actual.state.encoded()) == test["canonical_sha256"]!.string!,"whole actual PHP canonical hash \(id)")
            try check(actual.state["clubs"]!.array!.count == 176,"all clubs")
            try check(actual.state["players"]!.array!.count == 3520,"all players")
            try check(try LocalWorldState(data:actual.encoded()) == actual,"whole world envelope roundtrip")
            successes += 1
            print("PASS actual PHP world \(id)")
        }
        try check(successes >= 7 && failures >= 1,"representative real worlds and rejection")
        let unseen = try factory.create(baseSeed:927451,humanClubName:"Offline Independent Club")
        try check(unseen.state["base_seed"]?.integer == 927451,"unseen seed generated")
        try check(unseen.state["clubs"]!.array![0]["name"]?.string == "Offline Independent Club","custom club generated, not oracle replay")
        let other = try factory.create(baseSeed:927452,humanClubName:"Offline Independent Club")
        try check(unseen.state["calendar"]?["friendly_opponents"] != other.state["calendar"]?["friendly_opponents"],"different new seed drives new world")
        for override in [LocalJSONValue.object(["name":.string("X"),"default_formation":.string("4-4-2-standard"),"display_order":.bool(true)]),.object(["name":.string("X"),"default_formation":.string("4-4-2-standard"),"opening_transfer_budget_minor_units":.integer(.max)])] {
            do { _ = try factory.create(baseSeed:1,clubOverrides:["Chelsea":override]) }
            catch LocalWorldFactory.Failure.invalidOverride { checks += 1; continue }
            throw Failure.failed("invalid override accepted")
        }
        print("PASS \(checks) local world checks; \(successes) complete actual PHP worlds, \(failures) actual rejection; generation only")
    }
}
