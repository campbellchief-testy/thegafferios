import Foundation

@main struct CoreTests {
    static var checks = 0
    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw TestFailure.failed(message) }; checks += 1
    }
    enum TestFailure: Error { case failed(String) }
    static func rejects(_ label: String, _ work: () throws -> Void) throws {
        do { try work() } catch { checks += 1; return }
        throw TestFailure.failed("accepted: \(label)")
    }
    static func main() throws {
        let args = CommandLine.arguments
        let oracleData = try Data(contentsOf: URL(fileURLWithPath: args[1]))
        try check(GameDataBundle.hash(oracleData) == "34d01176c85c190c8a1b417c9387a09096f6c3d69222dcadf2ee209e5b44baab", "actual PHP oracle pin")
        let oracle = try JSONSerialization.jsonObject(with: oracleData) as! [String: Any]
        for (key, named) in [("rng_cases", false), ("named_cases", true)] {
            for test in oracle[key] as! [[String: Any]] {
                var rng = named
                    ? SeededRandom.named(baseSeed: (test["base_seed"] as! NSNumber).int64Value, stream: test["stream"] as! String)
                    : SeededRandom(seed: (test["constructor_seed"] as! NSNumber).int64Value)
                try check(Int64(rng.state) == (test["initial_state"] as! NSNumber).int64Value, "oracle initial state")
                for operation in test["operations"] as! [[String: Any]] {
                    let kind = operation["kind"] as! String
                    var value: Int64?; var error: Error?
                    do {
                        switch kind {
                        case "next": value = rng.next()
                        case "state": value = Int64(rng.state)
                        case "between": value = try rng.between((operation["min"] as! NSNumber).int64Value, (operation["max"] as! NSNumber).int64Value)
                        default: throw TestFailure.failed("unknown oracle operation")
                        }
                    } catch let caught { error = caught }
                    let expectsError = operation["expected_error"] as? String
                    try check((error != nil) == (expectsError != nil), "oracle error")
                    if expectsError != nil { try check(error as? SeededRandom.RandomFailure == .invalidInterval, "PHP invalid interval classification") }
                    else { try check(value == (operation["expected_value"] as! NSNumber).int64Value, "actual PHP value") }
                    try check(Int64(rng.state) == (operation["expected_state"] as! NSNumber).int64Value, "actual PHP state")
                }
            }
        }
        let bundleData = try Data(contentsOf: URL(fileURLWithPath: args[2]))
        let bundle = try GameDataBundle(data: bundleData)
        let catalogue = oracle["catalogue"] as! [String: Any]
        let divisions = catalogue["ordered_divisions"] as! [[String: Any]]
        try check(divisions.map { $0["name"] as! String } == GameDataBundle.divisionOrder, "actual division order")
        for division in divisions {
            let names = bundle.value["clubs"]![division["name"] as! String]!.array!.map { $0.string! }
            try check(names == division["source_names"] as! [String], "actual club source order")
        }
        let ordered = catalogue["ordered_clubs"] as! [[String: Any]]
        for club in ordered {
            let name = club["source_name"] as! String
            let squad = bundle.value["squads"]![name]!.array!
            try check(squad.count == (club["squad_size"] as! NSNumber).intValue, "actual squad count")
            let ids = squad.map { $0["source_player_id"]!.integer! }
            try check(ids == (club["player_source_ids"] as! [NSNumber]).map(\.int64Value), "actual player order")
        }
        var content = bundle.value.object!; content.removeValue(forKey: "checksum")
        let canonical = try LocalJSONValue.object(content).encoded()
        try check(GameDataBundle.hash(canonical) == GameDataBundle.checksum, "PHP canonical bundle checksum")
        var damaged = bundleData; damaged[0] ^= 1
        try rejects("modified resource") { _ = try GameDataBundle(data: damaged) }
        try rejects("truncated resource") { _ = try GameDataBundle(data: bundleData.dropLast()) }
        let state = try LocalJSONValue.decode(Data("{\"unknown\":null,\"flag\":true,\"zero\":0,\"float\":1.0,\"fraction\":-0.125,\"array\":[3,2,1],\"nested\":{\"utf8\":\"é/⚽\"}}".utf8))
        let world = try LocalWorldState(state: state)
        try check(try LocalWorldState(data: world.encoded()) == world, "lossless structural envelope roundtrip")
        try check(state["float"] == .number(1), "floating token preserved")
        try check(state["zero"] == .integer(0), "integer token preserved")
        try check(state["flag"] == .bool(true), "boolean distinguished")
        for text in ["9223372036854775808", "-9223372036854775809", "1e999", "{\"a\":1,\"a\":2}", "{\"a\":1,\"\\u0061\":2}", "[1,]", "01", "true junk", "\"\\uD800\""] {
            try rejects("invalid JSON \(text)") { _ = try LocalJSONValue.decode(Data(text.utf8)) }
        }
        try rejects("schema") { _ = try LocalWorldState(data: Data("{\"schema_version\":2,\"state\":{}}".utf8)) }
        try rejects("schema float") { _ = try LocalWorldState(data: Data("{\"schema_version\":1.0,\"state\":{}}".utf8)) }
        try rejects("state not object") { _ = try LocalWorldState(state: .array([])) }
        try rejects("unknown envelope field") { _ = try LocalWorldState(data: Data("{\"schema_version\":1,\"state\":{},\"extra\":1}".utf8)) }
        try rejects("nonfinite") { _ = try LocalJSONValue.number(.infinity).encoded() }
        for integer in [Int64.min, Int64.max, 9_007_199_254_740_992] {
            try check(try LocalJSONValue.decode(LocalJSONValue.integer(integer).encoded()) == .integer(integer), "full Int64 roundtrip")
        }
        try rejects("non-file resource URL before reading") { _ = try GameDataBundle(fileURL: URL(string: "https://invalid.example/resource")!) }
        try check(try LocalJSONValue.decode(Data("null".utf8), maximumBytes: 4) == .null, "exact decode cap")
        try rejects("one byte over cap") { _ = try LocalJSONValue.decode(Data("null ".utf8), maximumBytes: 4) }
        try check(try LocalJSONValue.null.encoded(maximumBytes: 4) == Data("null".utf8), "exact encode cap")
        try rejects("encode cap") { _ = try LocalJSONValue.null.encoded(maximumBytes: 3) }
        let deep = String(repeating: "[", count: 130) + "0" + String(repeating: "]", count: 130)
        try rejects("depth") { _ = try LocalJSONValue.decode(Data(deep.utf8)) }
        var overflow = SeededRandom(seed: 12)
        try rejects("unsupported overflowing interval") { _ = try overflow.between(.min, .max) }
        try check(overflow.state == 12, "overflow no draw")
        print("PASS \(checks) checks; actual PHP RNG/catalogue oracle; local foundation only")
    }
}
