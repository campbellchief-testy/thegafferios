import Foundation

@main struct MatchSupportTests {
    static var checks = 0
    enum Failure: Error { case failed(String) }
    static func check(_ condition: @autoclosure () throws -> Bool, _ label: String) throws {
        guard try condition() else { throw Failure.failed(label) }; checks += 1
    }
    static func int(_ value: LocalJSONValue?) throws -> Int {
        guard let result = value?.integer else { throw Failure.failed("oracle integer") }; return Int(result)
    }
    static func strings(_ value: LocalJSONValue?) throws -> [String:String] {
        guard let object = value?.object else { return [:] }
        return try object.mapValues { value in guard let string = value.string else { throw Failure.failed("oracle tactic") }; return string }
    }
    static func keys(_ value: LocalJSONValue?) throws -> [Int] { try (value?.array ?? []).map { try int($0) } }
    static func personal(_ value: LocalJSONValue?) throws -> [Int:[String:String]] {
        var result: [Int:[String:String]] = [:]
        for (key,value) in value?.object ?? [:] { guard let number = Int(key) else { throw Failure.failed("personal key") }; result[number] = try strings(value) }
        return result
    }
    static func main() {
        do { try run() }
        catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func run() throws {
        let args = CommandLine.arguments
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1]))
        let fixtureData = try Data(contentsOf:URL(fileURLWithPath:args[2]))
        try check(GameDataBundle.hash(fixtureData) == "df2bd09e710a30eb44897cc2508e394c98ed44190f440ccd712df1c2310c0928", "actual PHP match capture pin")
        let oracle = try LocalJSONValue.decode(fixtureData,maximumBytes:134_217_728)
        try check(oracle["schema_version"]?.integer == 1,"schema")
        var worlds: [String:LocalWorldState] = [:]
        for record in oracle["worlds"]!.array! {
            let input = record["input"]!, id = record["id"]!.string!
            var overrides: [String:LocalJSONValue] = [:]
            for entry in input["metadata_overrides"]?.array ?? [] { overrides[entry["target_id"]!.string!] = entry["payload"]! }
            let world = try LocalWorldFactory(bundle:bundle).create(baseSeed:input["base_seed"]!.integer!,humanClubName:input["human_club_name"]!.string!,country:input["country"]!.string!,clubOverrides:overrides)
            try check(GameDataBundle.hash(world.state.encoded()) == record["canonical_sha256"]!.string!,"fresh actual world \(id)")
            worlds[id] = world
        }
        guard let helpers = oracle["helper_cases"]?.array, !helpers.isEmpty else { throw Failure.failed("missing actual helper matrix") }
        for record in helpers {
            let kind = record["kind"]!.string!, input = record["input"]!, expected = record["expected"]!, id = record["id"]!.string!
            let actual: LocalJSONValue
            switch kind {
            case "formation_tactics":
                let formation = input["formation"]!.string!, tactics = try strings(input["tactics"])
                let units = Dictionary(uniqueKeysWithValues:["defence","midfield","attack"].map { ($0,LocalJSONValue.integer(Int64(LocalTeamTactics.unitModifier(LocalTeamTactics.normalize(tactics),unit:$0)))) })
                actual = .object(["roles":.array(LocalMatchRules.roles(for:formation).map(LocalJSONValue.string)),"normalized":.object(LocalTeamTactics.normalize(tactics).mapValues(LocalJSONValue.string)),"units":.object(units),"mentality":.string(LocalTeamTactics.mentality(LocalTeamTactics.normalize(tactics))),"profile":LocalTeamTactics.formationProfile(formation,tactics:tactics).jsonValue])
            case "suitability":
                let result = LocalMatchRules.suitability(natural:input["natural"]!.string!,assigned:input["assigned"]!.string!,formation:input["formation"]?.string,playerKey:input["player_key"]?.integer.map(Int.init),skill:input["skill"]?.string)
                actual = .object(["assessment":.object(["label":.string(result.label),"percent":.integer(Int64(result.percent))]),"unit":.string(LocalMatchRules.unit(input["assigned"]!.string!))])
            case "confidence":actual = .integer(Int64(LocalMatchRules.effectiveConfidence(try int(input["confidence"]))))
            case "player_skills":
                let player = input["player"]!.object!
                actual = .object(["attributes":.object(LocalMatchSkills.attributes(player).mapValues { .integer(Int64($0)) }),"profile":.object(LocalMatchSkills.profile(player).mapValues(LocalJSONValue.string)),"experience":.integer(Int64(LocalMatchSkills.experience(player))),"leadership":.integer(Int64(LocalMatchSkills.leadership(player))),"match_ability":.integer(Int64(LocalMatchSkills.matchAbility(player)))])
            case "strength":
                let world = worlds[input["world_id"]!.string!]!
                actual = try LocalTeamStrength.calculate(world:world,starting:keys(input["starting"]),formation:input["formation"]!.string!,home:input["home"] == .bool(true),tactics:strings(input["tactics"]),individualTactics:personal(input["individual_tactics"])).jsonValue
            case "validation":
                var state = worlds[input["world_id"]!.string!]!.state.object!
                var players = state["players"]!.array!
                for mutation in input["player_mutations"]?.array ?? [] {
                    let key = mutation["player_key"]!.integer!
                    let index = players.firstIndex { $0["player_key"]?.integer == key }!
                    var player = players[index].object!
                    for (field,value) in mutation["fields"]!.object! { player[field] = value }
                    players[index] = .object(player)
                }
                state["players"] = .array(players)
                let world = try LocalWorldState(state:.object(state)), before = try world.encoded()
                var errorClass: LocalJSONValue = .null, errorMessage: LocalJSONValue = .null
                do { try LocalLineupValidator.validate(world:world,clubKey:int(input["club_key"]),starting:keys(input["starting"]),bench:keys(input["bench"]),formation:input["formation"]!.string!) }
                catch let failure as LocalLineupValidator.Failure { errorClass = .string("DomainException"); errorMessage = .string(failure.message) }
                actual = .object(["error_class":errorClass,"error_message":errorMessage,"world_unchanged":.bool(try world.encoded() == before)])
            case "attempt":
                var rng = SeededRandom(seed:input["seed"]!.integer!)
                let outcome = try LocalAttemptResolver.resolve(attempt:int(input["attempt_strength"]),block:int(input["block_strength"]),accuracy:int(input["accuracy_strength"]),goalkeeper:int(input["goalkeeper_strength"]),rng:&rng,valid:input["valid"] != .bool(false),deflectionCanBecomeOwnGoal:input["deflection_can_be_own_goal"] == .bool(true))
                actual = .object(["outcome":.string(outcome.rawValue),"final_state":.integer(Int64(rng.state))])
            case "goal_pattern":
                var rng = SeededRandom(seed:input["seed"]!.integer!)
                let selected = try keys(input["player_keys"]), roleNames = LocalMatchRules.roles(for:input["formation"]!.string!)
                let roles = Dictionary(uniqueKeysWithValues:zip(selected,roleNames))
                let type = try LocalGoalPatterns.select(tactics:strings(input["tactics"]),roles:roleNames,rng:&rng)
                let assist = try LocalGoalPatterns.assist(type:type,playerKeys:selected,roles:roles,scorer:int(input["scorer_key"]),rng:&rng)
                actual = .object(["type":.string(type.rawValue),"assist_player_key":assist.map { .integer(Int64($0)) } ?? .null,"final_state":.integer(Int64(rng.state))])
            default:throw Failure.failed("unhandled actual helper \(kind)")
            }
            try check(actual == expected,"actual PHP helper \(id) (exact typed output mismatch)")
        }
        for record in oracle["numeric_cases"]!.array! {
            let id = record["id"]!.string!, bits = UInt64(record["input_ieee754_be_hex"]!.string!,radix:16)!
            let value = Double(bitPattern:bits)
            try check("{\"value\":" + (try LocalPHPNumber.canonicalScalar(value)) + "}" == record["expected_canonical"]!.string!, "actual PHP number bytes \(id)")
            for rounded in record["rounds"]!.array! {
                let precision = try int(rounded["precision"]), expectedBits = UInt64(rounded["result_ieee754_be_hex"]!.string!,radix:16)!
                let result = try LocalPHPNumber.rounded(value,precision:precision)
                try check(result.bitPattern == expectedBits,"actual PHP rounded bits \(id)/\(precision)")
                try check("{\"value\":" + (try LocalPHPNumber.canonicalScalar(result)) + "}" == rounded["expected_canonical"]!.string!,"actual PHP round bytes \(id)/\(precision)")
                if let integer = rounded["expected_int"]?.integer { try check(try LocalPHPNumber.roundedInteger(value) == integer,"actual PHP round Int \(id)") }
            }
        }
        print("PASS \(checks) actual PHP match support checks; compatibility/spatial kernels remain next")
    }
}
