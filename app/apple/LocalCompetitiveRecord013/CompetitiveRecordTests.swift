import Foundation

@main struct CompetitiveRecordTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    // Replaced only with the SHA of an actual reviewed PHP capture, never expected formulas.
    static let expectedFixtureSHA = "1d0a88feec1e14347be4a76bce83f084ee43a3e81daad935e3462a0345a5e111"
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
    /// Explicit helper input derived from the genuine first case, not another generated match.
    static func injuryProbe(_ record: LocalJSONValue) throws {
        let input = record["input"]!, index = Int(input["fixture_index"]!.integer!)
        var fields = input["world"]!.object!, players = fields["players"]!.array!
        let home = fields["fixtures"]!.array![index]["home_club_key"]!
        guard let playerIndex = players.firstIndex(where:{$0["club_key"] == home}) else { throw Failure.failed("actual fixture roster missing") }
        var player = players[playerIndex].object!
        player["injury_matches"] = .integer(3); player["fitness"] = .integer(37)
        players[playerIndex] = .object(player); fields["players"] = .array(players)
        let before = try LocalWorldState(state:.object(fields))
        guard CommandLine.arguments.count == 4, CommandLine.arguments[2] == "--injury-probe-only" else { throw Failure.failed("actual PHP probe path required") }
        let probeData = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[3]))
        let probe = try LocalJSONValue.decode(probeData,maximumBytes:33_554_432)
        try check(probe["schema_version"] == .integer(1),"actual probe schema")
        try check(probe["normative_corpus_sha256"] == .string(expectedFixtureSHA),"probe binds unchanged genuine corpus")
        try check(probe["source_case_id"] == .string("actual-home"),"probe original case")
        try check(probe["oracle"]?["commit"] == .string("3bb0dc5576841afe3cd68cf4910514b552dc1c67"),"probe actual PHP revision")
        try check(probe["player_index"] == .integer(Int64(playerIndex)),"same first actual-home roster player")
        try compare(before.state,probe["input"]!["world"]!,"actual PHP patched input")
        try check(GameDataBundle.hash(before.state.encoded()) == probe["pre_world_sha256"]!.string!,"actual PHP patched preworld hash")
        try compare(input["result"]!,probe["input"]!["result"]!,"same genuine supplied private result")
        try check(GameDataBundle.hash(input["result"]!.encoded()) == probe["result_sha256"]!.string!,"same genuine private result hash")
        try check(probe["input"]?["fixture_index"] == .integer(Int64(index)) && probe["input"]?["rank_tables"] == .bool(true),"same actual source call arguments")
        let output = try LocalCompetitiveRecord.record(world:before,fixtureIndex:index,result:input["result"]!,rankTables:true)
        try compare(output.state,probe["expected_world"]!,"complete actual PHP injury probe world")
        try check(GameDataBundle.hash(output.state.encoded()) == probe["world_sha256"]!.string!,"complete actual PHP injury probe world hash")
        let saved = output.state["players"]!.array![playerIndex]
        try check(saved["injury_matches"] == .integer(3),"nonzero actual injury_matches key preserved")
        try check(saved["fitness"] == .integer(37),"nonzero fitness preserved")
        try check(before.state == .object(fields),"derived caller input immutable")
    }
    static func main() {
        do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func run() throws {
        let data = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        try check(GameDataBundle.hash(data) == expectedFixtureSHA,"actual oracle bytes")
        let fixture = try LocalJSONValue.decode(data,maximumBytes:268_435_456)
        try check(fixture["schema_version"] == .integer(1),"schema1")
        try check(fixture["oracle"]?["commit"] == .string("3bb0dc5576841afe3cd68cf4910514b552dc1c67"),"actual source revision")
        let cases = fixture["cases"]!.array!
        try check(cases.count == 7,"three genuine and four labelled derived cases")
        if CommandLine.arguments.dropFirst(2).contains("--injury-probe-only") {
            try injuryProbe(cases[0])
            print("PASS competitive record injury probe: \(checks) checks; actual PHP complete-world parity for labelled nonzero injury_matches/fitness input")
            return
        }
        var rankingFlags: Set<Bool> = []
        for record in cases {
            let id = record["id"]!.string!, input = record["input"]!, before = try LocalWorldState(state:input["world"]!)
            let result = input["result"]!, index = Int(input["fixture_index"]!.integer!)
            guard case .bool(let rankTables) = input["rank_tables"]! else { throw Failure.failed("strict rank flag") }
            rankingFlags.insert(rankTables)
            try check(GameDataBundle.hash(before.state.encoded()) == record["pre_world_sha256"]!.string!,id+" actual prestate")
            try check(GameDataBundle.hash(result.encoded()) == record["result_sha256"]!.string!,id+" actual raw private result")
            let output = try LocalCompetitiveRecord.record(world:before,fixtureIndex:index,result:result,rankTables:rankTables)
            try compare(output.state,record["expected_world"]!,id+" world")
            try check(GameDataBundle.hash(output.state.encoded()) == record["world_sha256"]!.string!,id+" complete canonical hash")
            try check(before.state == input["world"]!,id+" input value unchanged")
            for field in ["fixtures","calendar","economy","living","managed_matches_played"] { try check(before.state[field] == output.state[field],id+" caller-owned "+field) }
            let original = before.state["players"]!.array!, updated = output.state["players"]!.array!
            try check(original.count == updated.count,id+" no player creation")
            for i in original.indices {
                for field in ["fitness","injury_matches"] { try check(original[i][field] == updated[i][field],id+" fitness boundary") }
            }
            let twice = try LocalCompetitiveRecord.record(world:output,fixtureIndex:index,result:result,rankTables:rankTables)
            try check(twice != output,id+" source nonidempotency")
            try check(record["observed"]?["repeat_is_nonidempotent"] == .bool(true),id+" actual repeated source check")
            do {
                _ = try LocalCompetitiveRecord.record(world:before,fixtureIndex:-1,result:result,rankTables:rankTables)
                throw Failure.failed("adapter invalid-index guard absent")
            } catch LocalCompetitiveRecord.Failure.malformedInput { checks += 1 }
            var malformed = result.object!; malformed.removeValue(forKey:"man_of_the_match")
            do {
                _ = try LocalCompetitiveRecord.record(world:before,fixtureIndex:index,result:.object(malformed),rankTables:rankTables)
                throw Failure.failed("late adapter malformed-result guard absent")
            } catch LocalCompetitiveRecord.Failure.malformedInput { checks += 1 }
            try check(before.state == input["world"]!,id+" late error publishes no mutation")
        }
        try check(rankingFlags == Set([true,false]),"both rank branches")
        print("PASS competitive record: \(checks) checks, \(cases.count) complete source worlds; no matchday/runtime activation")
    }
}
