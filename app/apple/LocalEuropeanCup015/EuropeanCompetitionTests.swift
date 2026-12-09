import Foundation
import CryptoKit
import Darwin

@main struct EuropeanCompetitionTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ message: String) throws { guard try value() else { throw Failure.failed(message) }; checks += 1 }
    static func hash(_ value: LocalJSONValue) throws -> String { SHA256.hash(data:try value.encoded()).map{String(format:"%02x",$0)}.joined() }
    static func load(_ url: URL) throws -> LocalJSONValue { try LocalJSONValue.decode(Data(contentsOf:url)) }
    static func compare(_ a: LocalJSONValue, _ e: LocalJSONValue, _ path: String) throws {
        switch(a,e) {
        case let(.object(a),.object(e)):try check(Set(a.keys) == Set(e.keys),path+" keys");for k in e.keys.sorted(){try compare(a[k]!,e[k]!,path+"."+k)}
        case let(.array(a),.array(e)):try check(a.count == e.count,path+" count");for i in e.indices{try compare(a[i],e[i],path+"[\(i)]")}
        default:try check(a == e,path)
        }
    }
    static func order(_ value: LocalJSONValue) throws -> [String] {
        guard let list = value.array else { throw Failure.failed("order must be a list") };let names = list.compactMap(\.string);try check(names.count == list.count,"all source order names strings");return names
    }
    static func patch(_ value: LocalJSONValue, path: ArraySlice<LocalJSONValue>, row: LocalJSONValue) throws -> LocalJSONValue {
        guard let key = path.first else { return row["value"]! }
        if let index = key.integer,var list = value.array {
            guard index >= 0,index < list.count else { throw Failure.failed("input patch index") }
            guard row["remove"] != .bool(true) else { throw Failure.failed("no array-hole normalization") };list[Int(index)] = try patch(list[Int(index)],path:path.dropFirst(),row:row);return .array(list)
        }
        guard let name = key.string,var fields = value.object else { throw Failure.failed("input patch object") }
        if path.count == 1 { if row["remove"] == .bool(true) { fields.removeValue(forKey:name) } else { fields[name] = row["value"]! } }
        else { guard let child = fields[name] else { throw Failure.failed("missing input patch path") };fields[name] = try patch(child,path:path.dropFirst(),row:row) };return .object(fields)
    }
    static func patched(_ world: LocalWorldState, _ patches: [LocalJSONValue]) throws -> LocalWorldState {
        var value = world.state;for row in patches { value = try patch(value,path:row["path"]!.array![...],row:row) };return try LocalWorldState(state:value)
    }
    static func validateFloats(_ world: LocalJSONValue, _ rows: [LocalJSONValue]) throws {
        for row in rows {
            var value = world
            for part in row["path"]!.array! {
                if let key = part.string,let child = value.object?[key] { value = child }
                else if let key = part.integer,let list = value.array,key >= 0,key < list.count { value = list[Int(key)] }
                else if let key = part.integer,let child = value.object?[String(key)] { value = child }
                else { throw Failure.failed("actual float path absent") }
            }
            guard case .number(let number) = value else { throw Failure.failed("actual PHP float path lost number type") }
            try check(row["php_type"] == .string("float"),"actual float type")
            try check(String(format:"%016llx",number.bitPattern) == row["ieee754_be_hex"]!.string!,"actual float IEEE754 bits")
            try check("{\"value\":"+(try LocalPHPNumber.canonicalScalar(number))+"}" == row["canonical"]!.string!,"actual float wrapped PHP canonical bytes")
        }
    }
    static func runCase(_ row: LocalJSONValue) throws {
        let id = row["id"]!.string!;print("START case \(id)")
        var state = try LocalEuropeanCompetitionState(world:LocalWorldState(state:row["input_world"]!),competitionOrder:order(row["input_competition_order"]!))
        try check(hash(state.world.state) == row["input_world_sha256"]!.string!,id+" reconstructed complete input hash")
        for step in row["steps"]!.array! {
            let operation = step["operation"]!.string!;print("START step \(id).\(operation)")
            let before = try patched(state.world,step["declared_patches"]!.array!)
            state = try LocalEuropeanCompetitionState(world:before,competitionOrder:state.competitionOrder)
            try check(hash(state.world.state) == step["before_world_sha256"]!.string!,id+" source-ordered prehash")
            try check(state.competitionOrder == order(step["competition_order_before"]!),id+" explicit input order")
            let original = state,result: LocalEuropeanCompetitionState
            switch operation {
            case "initialize":result = try LocalEuropeanCompetitionRuntime.initialize(state:state)
            case "advanceCompletedStages":result = try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:state)
            case "prepareNextSeason":result = try LocalEuropeanCompetitionRuntime.prepareNextSeason(state:state)
            case "codec_reopen":
                // Explicit test persistence boundary only, proved against actual source encode/decode metadata.
                let encoded = try state.world.state.encoded(), reopened = try LocalWorldState(state:LocalJSONValue.decode(encoded))
                let names = reopened.state["european_competitions"]?.object?.keys.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)} ?? []
                try check(SHA256.hash(data:encoded).map{String(format:"%02x",$0)}.joined() == step["codec_boundary"]!["checksum"]!.string!,"actual codec persisted-byte checksum")
                result = try LocalEuropeanCompetitionState(world:reopened,competitionOrder:names)
            default:throw Failure.failed("unrecognized actual source operation")
            }
            try check(state == original,id+" value input unchanged")
            try compare(result.world.state,step["expected_world"]!,id+"."+operation)
            try check(hash(result.world.state) == step["world_sha256"]!.string!,id+" full canonical output hash")
            try check(result.competitionOrder == order(step["expected_competition_order"]!),id+" semantic order separate from hash")
            try check(step["expected_return"] == .null,"actual source void mutator/control return")
            try check(step["float_count"]?.integer == Int64(step["float_paths"]!.array!.count),"honest actual float paths")
            try validateFloats(step["expected_world"]!,step["float_paths"]!.array!)
            state = result;print("PASS step \(id).\(operation)")
        }
        print("PASS case \(id)")
    }
    static func rejectsOrder(_ world: LocalWorldState, _ order: [String]) throws {
        do { _ = try LocalEuropeanCompetitionState(world:world,competitionOrder:order);throw Failure.failed("accepted invalid explicit order") }
        catch LocalEuropeanCompetitionRuntime.Failure.invalidCompetitionOrder { checks += 1 }
    }
    /// Swift adapter magnitude guards, not PHP overflow-exception parity or generated games.
    static func rejectsMalformed(_ body: () throws -> Void, _ label: String) throws {
        do { try body();throw Failure.failed("accepted extreme adapter input: "+label) }
        catch LocalEuropeanCompetitionRuntime.Failure.malformedWorld { checks += 1 }
    }
    static func arithmeticControls(_ raw: LocalWorldState, _ names: [String], group: LocalWorldState?) throws {
        func changed(_ world: LocalWorldState, _ rows: [LocalJSONValue]) throws -> LocalWorldState { try patched(world,rows) }
        func set(_ path: [LocalJSONValue], _ value: LocalJSONValue) -> LocalJSONValue { .object(["path":.array(path),"value":value]) }
        func state(_ world: LocalWorldState) throws -> LocalEuropeanCompetitionState { try LocalEuropeanCompetitionState(world:world,competitionOrder:names) }
        let season = try state(changed(raw,[set([.string("calendar"),.string("season")],.integer(Int64.max))]))
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.prepareNextSeason(state:season)},"season increment")
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.initialize(state:season)},"season date year")
        try check(season.world.state["calendar"]?["season"] == .integer(Int64.max),"season rejection publishes no replacement")
        let division = raw.state["divisions"]!.array!.first{$0["name"] == .string("Euro Super League")}!,club = division["clubs"]!.array![0]
        let table = try changed(raw,[set([.string("tables"),club,.string("goals_for")],.integer(Int64.max)),set([.string("tables"),club,.string("goals_against")],.integer(-1))])
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.qualificationFields(world:table)},"table goal difference")
        try check(table.state["tables"]?.array?[Int(club.integer!)]["goals_for"] == .integer(Int64.max),"table rejection input retained")
        let ec = raw.state["european_competitions"]!["European Cup"]!,indexes = ec["fixture_indexes"]!.array!,tie = ec["ties"]!.array![0]
        var played: [LocalJSONValue] = []
        for index in indexes { played.append(set([.string("fixtures"),index,.string("home_goals")],.integer(0)));played.append(set([.string("fixtures"),index,.string("away_goals")],.integer(0))) }
        let scored = try state(changed(raw,played+[set([.string("fixtures"),tie["first_leg_fixture_index"]!,.string("home_goals")],.integer(Int64.max)),set([.string("fixtures"),tie["second_leg_fixture_index"]!,.string("away_goals")],.integer(1))]))
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:scored)},"tie aggregate")
        try check(scored.world.state["fixtures"]!.array![Int(tie["first_leg_fixture_index"]!.integer!)]["home_goals"] == .integer(Int64.max),"aggregate rejection value-copy")
        let round = try state(changed(raw,played+[set([.string("european_competitions"),.string("European Cup"),.string("round")],.integer(Int64.max))]))
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:round)},"next round increment")
        try check(round.world.state["european_competitions"]?["European Cup"]?["round"] == .integer(Int64.max),"round rejection value-copy")
        let unsupported = try state(changed(raw,played+[set([.string("european_competitions"),.string("European Cup"),.string("round")],.integer(6))]))
        do { _ = try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:unsupported);throw Failure.failed("unsupported round accepted") }
        catch LocalEuropeanCompetitionRuntime.Failure.unsupportedRound { checks += 1 }
        try check(unsupported.world.state["european_competitions"]?["European Cup"]?["round"] == .integer(6),"unsupported round publishes no replacement")
        let leg = try state(changed(raw,[set([.string("fixtures"),indexes[0],.string("leg")],.integer(Int64.min))]))
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.initialize(state:leg)},"leg decrement")
        let maxFirst = LocalTwoLegContext(firstLegHome:Int.max,firstLegAway:0)
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.tieState(firstLeg:maxFirst,secondLegHome:0,secondLegAway:1)},"before selected context arithmetic")
        let minFirst = LocalTwoLegContext(firstLegHome:0,firstLegAway:Int.min)
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.tieState(firstLeg:minFirst,secondLegHome:-1,secondLegAway:0)},"negative aggregate before selected helper")
        guard let group = group,let groups = group.state["european_competitions"]?["European Cup"]?["groups"]?.array,let first = groups.first else { throw Failure.failed("actual group context missing") }
        let groupIndexes = group.state["european_competitions"]!["European Cup"]!["fixture_indexes"]!.array!,home = first["clubs"]!.array![0]
        var groupPatches: [LocalJSONValue] = []
        for index in groupIndexes { groupPatches += [set([.string("fixtures"),index,.string("home_goals")],.integer(0)),set([.string("fixtures"),index,.string("away_goals")],.integer(0))] }
        let homeGames = first["fixture_indexes"]!.array!.filter{group.state["fixtures"]!.array![Int($0.integer!)]["home_club_key"] == home}
        try check(homeGames.count >= 2,"actual repeated home fixtures available")
        for index in homeGames.prefix(2) { groupPatches.append(set([.string("fixtures"),index,.string("home_goals")],.integer(Int64.max))) }
        let extremeGroup = try state(changed(group,groupPatches))
        try rejectsMalformed({_ = try LocalEuropeanCompetitionRuntime.advanceCompletedStages(state:extremeGroup)},"group cumulative goals")
        try check(extremeGroup.world.state["fixtures"]!.array![Int(homeGames[0].integer!)]["home_goals"] == .integer(Int64.max),"group rejection publishes no replacement")
    }
    static func main() throws {
        setbuf(stdout,nil);let directory = URL(fileURLWithPath:CommandLine.arguments[1]),contexts = try load(directory.appendingPathComponent("contexts.json")),reads = try load(directory.appendingPathComponent("reads.json"))
        var worlds: [String:LocalWorldState] = [:]
        for row in contexts.array! { let world = try LocalWorldState(state:row["world"]!);worlds[row["id"]!.string!] = world;try check(hash(world.state) == row["canonical_sha256"]!.string!,"actual complete raw/reopened context hash");_ = try LocalEuropeanCompetitionState(world:world,competitionOrder:order(row["competition_order"]!)) }
        let files = try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasPrefix("case-")}.sorted{$0.lastPathComponent < $1.lastPathComponent}
        var groupAdapterInput: LocalWorldState?
        for file in files { try autoreleasepool {
            let row = try load(file)
            if row["id"] == .string("ec-groups-stable-ties") { groupAdapterInput = try LocalWorldState(state:row["input_world"]!) }
            try runCase(row)
        } }
        for row in reads["qualification_reads"]!.array! {
            let before = try patched(worlds[row["context_id"]!.string!]!,row["declared_patches"]!.array!)
            try check(hash(before.state) == row["input_world_sha256"]!.string!,"qualification input hash")
            let season = row["season"]?.integer.map(Int.init)
            if row["expected_error"] == .string("DomainException") {
                do { _ = try LocalEuropeanCompetitionRuntime.qualificationFields(world:before,season:season);throw Failure.failed("insufficient field source rejection absent") }
                catch LocalEuropeanCompetitionRuntime.Failure.insufficientQualifiedField { checks += 1 }
            } else { let fields = try LocalEuropeanCompetitionRuntime.qualificationFields(world:before,season:season);try compare(.object(fields.mapValues{.array($0.map{.integer(Int64($0))})}),row["expected"]!,"actual qualification result") }
            try check(hash(before.state) == row["input_world_sha256"]!.string!,"qualification value input unchanged")
        }
        for row in reads["fixture_reads"]!.array! {
            if row["kind"] == .string("predicate") { try check(.bool(LocalEuropeanCompetitionRuntime.isEuropeanFixture(fixture:row["fixture"]!)) == row["expected"]!,"actual strict competition predicate");continue }
            let world = try patched(worlds[row["context_id"]!.string!]!,row["declared_patches"]!.array!),result = try LocalEuropeanCompetitionRuntime.decidingLegContext(world:world,fixture:row["fixture"]!)
            let value = result.map{LocalJSONValue.object(["first_leg_home":.integer(Int64($0.firstLegHome)),"first_leg_away":.integer(Int64($0.firstLegAway))])} ?? .null
            try compare(value,row["expected"]!,"actual deciding context")
            try check(hash(world.state) == row["input_world_sha256"]!.string!,"context read immutable")
        }
        for row in reads["tie_states"]!.array! {
            let first = row["first_leg"]!,context = LocalTwoLegContext(firstLegHome:Int(first["first_leg_home"]!.integer!),firstLegAway:Int(first["first_leg_away"]!.integer!))
            let value = try LocalEuropeanCompetitionRuntime.tieState(firstLeg:context,secondLegHome:Int(row["second_leg_home"]!.integer!),secondLegAway:Int(row["second_leg_away"]!.integer!));try compare(value.value,row["expected"]!,"actual TwoLegTie state")
        }
        let raw = worlds["raw-custom0"]!,actual = try order(contexts.array!.first{$0["id"] == .string("raw-custom0")}!["competition_order"]!)
        try rejectsOrder(raw,[]);try rejectsOrder(raw,actual+[actual[0]]);try rejectsOrder(raw,actual+["Unknown"]);try rejectsOrder(raw,Array(actual.dropLast()))
        try arithmeticControls(raw,actual,group:groupAdapterInput)
        var missing = raw.state.object!;missing.removeValue(forKey:"european_competitions");let absent = try LocalWorldState(state:.object(missing))
        _ = try LocalEuropeanCompetitionState(world:absent,competitionOrder:[]);try rejectsOrder(absent,["European Cup"])
        var empty = raw.state.object!;empty["european_competitions"] = .array([]);_ = try LocalEuropeanCompetitionState(world:LocalWorldState(state:.object(empty)),competitionOrder:[])
        empty["european_competitions"] = .null;_ = try LocalEuropeanCompetitionState(world:LocalWorldState(state:.object(empty)),competitionOrder:[])
        let observed = reads["observed_tie_coverage"]!
        for key in ["aggregate_team_a","aggregate_team_b","away-goals_team_a","away-goals_team_b"] { try check((observed["resolutions"]?[key]?.integer ?? 0) > 0,"actual source positive branch "+key) }
        for key in ["int","null","string","bool"] { try check((observed["penalties_input_types"]?[key]?.integer ?? 0) > 0,"actual source winner/fallback type "+key) }
        let pair = reads["ordering_pair"]!
        try check(pair["paired-raw-completed"]?["pre"] == pair["paired-reopened-completed"]?["pre"],"identical canonical pair prehash")
        try check(pair["paired-raw-completed"]?["order"] != pair["paired-reopened-completed"]?["order"],"genuine distinct raw/reopened source order")
        try check(pair["paired-raw-completed"]?["post"] != pair["paired-reopened-completed"]?["post"],"genuine source append difference not normalized")
        print("PASS European015 \(checks) complete-world/order/read/tie/value checks; unselected pure domain only")
    }
}
