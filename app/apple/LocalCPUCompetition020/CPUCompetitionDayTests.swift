import Foundation
import CryptoKit
import Darwin

@main struct CPUCompetitionDayTests {
    typealias V = LocalJSONValue
    static var checks = 0
    enum TestFailure: Error { case failed(String) }
    static func check(_ value: Bool,_ label: String) throws { checks += 1;if !value { throw TestFailure.failed(label) } }
    static func load(_ url: URL) throws -> V { try V.decode(Data(contentsOf:url)) }
    static func field(_ v: V,_ key: String) throws -> V { guard let x = v[key] else { throw TestFailure.failed("Missing "+key) };return x }
    static func text(_ v: V,_ key: String) throws -> String { guard let x = v[key]?.string else { throw TestFailure.failed("Text "+key) };return x }
    static func int(_ v: V,_ key: String) throws -> Int { guard let n = v[key]?.integer,let x = Int(exactly:n) else { throw TestFailure.failed("Integer "+key) };return x }
    static func rows(_ v: V,_ key: String) throws -> [V] { guard let x = v[key]?.array else { throw TestFailure.failed("Array "+key) };return x }
    static func order(_ v: V,_ key: String) throws -> [String] { try rows(v,key).map { guard let s = $0.string else { throw TestFailure.failed("Order string") };return s } }
    // This is test-only PHP SnapshotCodec number serialization, not output normalization.
    static func canonical(_ v: V) throws -> Data {
        switch v {
        case .number(let n):return Data(try LocalPHPNumber.canonicalScalar(n).utf8)
        case .array(let a):var out = Data("[".utf8);for (i,x) in a.enumerated() { if i > 0 { out.append(44) };out.append(try canonical(x)) };out.append(93);return out
        case .object(let o):
            let keys = o.keys.sorted(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)})
            // SnapshotCodec116–120: sort lexically FIRST, then require strict canonical integer0..n-1.
            // This changes only serialized test bytes; the raw typed object remains unchanged.
            let list = keys.enumerated().allSatisfy { Int64($0.element) == Int64($0.offset) && String($0.offset) == $0.element }
            var out = Data((list ? "[" : "{").utf8)
            for (i,k) in keys.enumerated() {
                if i > 0 { out.append(44) }
                if !list { out.append(try V.string(k).encoded());out.append(58) }
                out.append(try canonical(o[k]!))
            }
            out.append(list ? 93 : 125);return out
        default:return try v.encoded()
        }
    }
    static func hash(_ v: V) throws -> String { SHA256.hash(data:try canonical(v)).map{String(format:"%02x",$0)}.joined() }
    static func equal(_ actual: V,_ expected: V,_ path: String) throws {
        checks += 1
        switch (actual,expected) {
        case (.array(let a),.array(let b)):
            guard a.count == b.count else { throw TestFailure.failed(path+" array count") };for i in a.indices { try equal(a[i],b[i],path+"[\(i)]") }
        case (.object(let a),.object(let b)):
            guard Set(a.keys) == Set(b.keys) else { throw TestFailure.failed(path+" object keys") };for k in b.keys.sorted() { try equal(a[k]!,b[k]!,path+"."+k) }
        case (.number(let a),.number(let b)):
            guard a.bitPattern == b.bitPattern else { throw TestFailure.failed(path+" float bits") }
        default:guard actual == expected else { throw TestFailure.failed(path+" value/type") }
        }
    }
    static func get(_ v: V,_ path: [V]) throws -> V {
        guard let head = path.first else { return v }
        let child: V
        if let key = head.string,let x = v[key] { child = x }
        else if let n = head.integer,let a = v.array,n >= 0,n < a.count { child = a[Int(n)] }
        else { throw TestFailure.failed("Missing float path") }
        return try get(child,Array(path.dropFirst()))
    }
    static func patch(_ v: V,_ path: [V],_ value: V?,_ remove: Bool) throws -> V {
        guard let head = path.first else { guard let value = value,!remove else { throw TestFailure.failed("Remove root") };return value }
        let tail = Array(path.dropFirst())
        if let key = head.string,var o = v.object {
            if tail.isEmpty && remove { o.removeValue(forKey:key) }
            else { o[key] = try patch(o[key] ?? .object([:]),tail,value,remove) };return .object(o)
        }
        if let n = head.integer,var a = v.array,n >= 0,n < a.count {
            if tail.isEmpty && remove { a.remove(at:Int(n)) } else { a[Int(n)] = try patch(a[Int(n)],tail,value,remove) };return .array(a)
        }
        throw TestFailure.failed("Invalid declared patch path")
    }
    static func patched(_ v: V,_ patches: [V]) throws -> V {
        var out = v
        for p in patches { out = try patch(out,rows(p,"path"),p["value"],p["remove"] == .bool(true)) };return out
    }
    static func floatPaths(_ v: V,_ expected: [V]) throws {
        var count = 0
        func visit(_ x: V) {
            switch x { case .number:count += 1;case .array(let a):for x in a { visit(x) };case .object(let o):for x in o.values { visit(x) };default:break }
        };visit(v);try check(count == expected.count,"exact PHP float count")
        for row in expected {
            let x = try get(v,rows(row,"path"));guard case .number(let n) = x else { throw TestFailure.failed("PHP float type erased") }
            try check(row["php_type"] == .string("float"),"PHP float tag")
            try check(String(format:"%016llx",n.bitPattern) == text(row,"ieee754_be_hex"),"PHP IEEE bits")
            let wrapped = V.object(["value":x]);try check(String(data:canonical(wrapped),encoding:.utf8) == text(row,"canonical"),"PHP wrapped number bytes")
        }
    }
    struct Context { let sha: String }
    static func validateContexts(_ url: URL) throws -> [String:Context] {
        guard let rows = try load(url).array else { throw TestFailure.failed("Full contexts required") }
        var compact: [String:Context] = [:]
        for row in rows {
            let id = try text(row,"id"),world = try field(row,"world"),sha = try text(row,"world_sha256")
            try check(try hash(world) == sha,"actual complete context "+id)
            try check(compact[id] == nil,"unique source context")
            compact[id] = Context(sha:sha)
        }
        try check(Set(compact.keys) == ["custom0","euro-nonzero","genuine-home","genuine-away"],"exact context set")
        return compact // Release all complete context worlds before decoding aggregate cases.
    }
    static func observed(_ before: V,_ after: V,_ source: V) throws {
        let oldPlayers = try rows(before,"players"),players = try rows(after,"players")
        try check(players.count >= oldPlayers.count,"source only appends emergency roster")
        try equal(.array(Array(players.dropFirst(oldPlayers.count))),field(source,"appended_emergency_players"),"all source emergency fields/order")
        let oldFixtures = try rows(before,"fixtures"),fixtures = try rows(after,"fixtures")
        try check(fixtures.count >= oldFixtures.count,"fixture append only")
        try equal(.array(Array(fixtures.dropFirst(oldFixtures.count))),field(source,"appended_fixtures"),"complete appended source fixtures")
        try check(source["calendar_strict_unchanged"] == .bool(before["calendar"] == after["calendar"]),"source calendar absence")
        try check(source["cups_strict_unchanged"] == .bool(before["cups"] == after["cups"]),"source cup presence/absence")
        var fitnessUnchanged = true
        for i in oldPlayers.indices {
            try check(players[i]["player_key"] == oldPlayers[i]["player_key"],"source preserves original roster key order")
            if players[i]["fitness"] != oldPlayers[i]["fitness"] || players[i]["injury_matches"] != oldPlayers[i]["injury_matches"] { fitnessUnchanged = false }
        }
        try check(source["players_fitness_injury_strict_unchanged"] == .bool(fitnessUnchanged),"actual fitness asymmetry")
        var newlyPlayed: [V] = []
        for i in oldFixtures.indices where oldFixtures[i]["home_goals"] == .null && fixtures[i]["home_goals"] != .null {
            newlyPlayed.append(.object(["fixture_index":.integer(Int64(i)),"fixture":fixtures[i],"previous":oldFixtures[i]]))
        }
        try equal(.array(newlyPlayed),field(source,"observed_newly_played_in_fixture_array_order_not_execution_trace"),"actual final mutation observation (not call-order log)")
    }
    static func fixtureIdentity(_ value: V) throws -> V {
        guard var fields = value.object else { throw TestFailure.failed("Fixture object required") }
        for key in ["home_goals","away_goals","winner_club_key"] { fields.removeValue(forKey:key) }
        return .object(fields)
    }
    static func runCase(_ row: V,_ contexts: [String:Context]) throws {
        let id = try text(row,"id"),contextID = try text(row,"context_id")
        try check(contexts[contextID] != nil,"known input context")
        var world = try LocalWorldState(state:field(row,"input_world"))
        try check(try hash(world.state) == text(row,"pre_world_sha256"),id+" constructed full preworld")
        try floatPaths(world.state,rows(row,"input_float_paths"))
        if let probe = row["source_callup_probe"],probe != .null {
            guard var state = world.state.object else { throw TestFailure.failed("Callup world required") }
            state["active_fixture_index"] = try field(probe,"active_fixture_index")
            let actual = try LocalLineupValidator.calledUpPlayers(world:LocalWorldState(state:.object(state)))
            try check(!actual.isEmpty,"actual callup branch nonvacuous")
            try equal(.array(actual.map{.integer(Int64($0))}),field(probe,"expected_player_keys"),"actual source round8 callup selection")
        }
        var appendedWitness: [Int:V] = [:],witnessOrder: [Int] = []
        var witnessedCutoff: String?
        for (i,step) in try rows(row,"steps").enumerated() {
            let before = world,label = id+" step\(i)",method = try text(step,"operation"),args = try field(step,"arguments"),expected = try field(step,"expected_world")
            try check(try hash(before.state) == text(step,"before_world_sha256"),label+" full source input identity")
            try check(try hash(expected) == text(step,"world_sha256"),label+" complete actual PHP postworld bytes")
            try floatPaths(expected,rows(step,"float_paths"))
            let sourceError = try field(step,"expected_error")
            var returned: String?,caught = false
            do {
                if method == "completePlayedMatchdays" { world = try LocalCPUCompetitionDays.completePlayedMatchdays(world:world,humanClubKey:int(args,"human_club_key")) }
                else if method == "advanceUnmanagedLeagueWeek" { let output = try LocalCPUCompetitionDays.advanceUnmanagedLeagueWeek(world:world);world = output.world;returned = output.date }
                else { throw TestFailure.failed("Unknown actual CPU source method") }
            } catch LocalSeasonSelection.Failure.insufficientHumanSquad {
                caught = true
                try check(sourceError["class"] == .string("DomainException") && sourceError["message"] == .string("The club does not have a valid senior match squad."),"precise actual source insufficient-human reason")
            }
            if sourceError != .null {
                try check(caught,"expected precise native selector error")
                try check(i == rows(row,"steps").count-1,"error is terminal, never silently continue from rollback")
                try equal(world.state,before.state,"native full value-copy rollback; NOT PHP partial-world parity")
                try check(try hash(world.state) == text(step,"before_world_sha256"),"native original hash unchanged")
                try check(step["native_error_policy"]?.string != nil,"source partial-world asymmetry explicitly retained")
                try check(step["source_world_strict_unchanged"] == .bool(before.state == expected),"actualPHP partial-state identity faithfully recorded")
            } else {
                try check(!caught,label+" unexpected throw")
                try equal(world.state,expected,label+" COMPLETE successful world")
                try check(try hash(world.state) == text(step,"world_sha256"),label+" full canonical parity")
                try floatPaths(world.state,rows(step,"float_paths"))
                let actualReturn: V = returned.map(V.string) ?? .null
                try equal(actualReturn,field(step,"expected_return"),label+" exact nullable date/void")
                try observed(before.state,world.state,field(step,"observed"))
                let witness = try field(step,"source_postloop_append_witness")
                if id == "managed-advance-after-fixed-candidate-loop" {
                    let cutoff = try text(witness,"actual_cutoff"),fixtureRows = try rows(world.state,"fixtures"),oldFixtures = try rows(before.state,"fixtures")
                    if try text(witness,"phase") == "first-unplayed" {
                        try check(i == 0,"first append witness phase")
                        let human = try int(args,"human_club_key")
                        var playedDates: [String] = []
                        for f in fixtureRows where f["home_goals"] != .null {
                            if try int(f,"home_club_key") == human || int(f,"away_club_key") == human { playedDates.append(try text(f,"date")) }
                        }
                        try check(playedDates.max(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}) == cutoff,"actual parameter-specific cutoff")
                        var eligible: [Int] = []
                        for k in oldFixtures.count..<fixtureRows.count {
                            let f = fixtureRows[k],date = try text(f,"date")
                            if try cutoff.utf8.lexicographicallyPrecedes(date.utf8) || LocalDomesticCupRuntime.isWatchableFinal(fixture:f) { continue }
                            if try int(f,"home_club_key") == human || int(f,"away_club_key") == human { continue }
                            try check(f["home_goals"] == .null && f["away_goals"] == .null,"eligible appended original index is unplayed after fixed loop")
                            eligible.append(k)
                        }
                        let entries = try rows(witness,"eligible_appended"),sourceIndexes = try entries.map{try int($0,"fixture_index")}
                        try check(!eligible.isEmpty && sourceIndexes == eligible,"nonvacuous exact complete full-eligibility append set")
                        for entry in entries {
                            let k = try int(entry,"fixture_index");try equal(fixtureRows[k],field(entry,"fixture"),"full original appended identity")
                            appendedWitness[k] = fixtureRows[k]
                        }
                        witnessOrder = eligible;witnessedCutoff = cutoff
                    } else {
                        try check(i == 1 && text(witness,"phase") == "following-scored" && !witnessOrder.isEmpty && witnessedCutoff == cutoff,"following witness phase")
                        let scored = try rows(witness,"scored_exact_indexes").map { value -> Int in guard let n = value.integer,let k = Int(exactly:n) else { throw TestFailure.failed("Witness index type") };return k }
                        try check(scored == witnessOrder,"same exact appended indexes on following invocation")
                        for k in witnessOrder {
                            guard let original = appendedWitness[k] else { throw TestFailure.failed("Missing first appended row") }
                            try equal(oldFixtures[k],original,"following input retains exact original index/identity")
                            try equal(fixtureIdentity(fixtureRows[k]),fixtureIdentity(original),"scored same fixture identity, no retargeting")
                            try check(fixtureRows[k]["home_goals"]?.integer != nil && fixtureRows[k]["away_goals"]?.integer != nil,"next actual native invocation scored original appended fixture")
                        }
                    }
                } else { try check(witness == .null,"no phantom append witness for another scenario") }
                for seed in try rows(step,"source_named_seed_identities_not_execution_trace") {
                    let index = try int(seed,"fixture_index"),stream = try text(seed,"stream")
                    try check(stream == (method == "completePlayedMatchdays" ? "league-" : "unemployed-")+String(index),"exact per-index source stream identity")
                    guard let base = before.state["base_seed"]?.integer else { throw TestFailure.failed("Actual seed missing") }
                    try check(Int(SeededRandom.named(baseSeed:base,stream:stream).state) == int(seed,"state"),"actual named seed state")
                }
                if method == "advanceUnmanagedLeagueWeek" {
                    try check(before.state["calendar"] == world.state["calendar"] && before.state["cups"] == world.state["cups"],"no invented unmanaged calendar/cup step")
                    let oldFixtures = try rows(before.state,"fixtures"),fixtures = try rows(world.state,"fixtures")
                    for k in oldFixtures.indices { try check(oldFixtures[k]["winner_club_key"] == fixtures[k]["winner_club_key"],"unmanaged preserves absent/existing winner field") }
                }
            }
            print("PASS \(label)");fflush(stdout)
        }
    }
    static func adapters() throws {
        let empty = try LocalWorldState(state:.object(["divisions":.array([]),"fixtures":.array([]),"active_fixture_index":.integer(99)]))
        let output = try LocalCPUCompetitionDays.advanceUnmanagedLeagueWeek(world:empty)
        try check(output.world == empty && output.date == nil,"no league means no ensure/rank/active cleanup")
        let badList = try LocalWorldState(state:.object(["divisions":.array([]),"fixtures":.string("bad")]))
        var badListCaught = false;do { _ = try LocalCPUCompetitionDays.advanceUnmanagedLeagueWeek(world:badList) } catch LocalCPUCompetitionDays.Failure.malformedWorld { badListCaught = true }
        try check(badListCaught,"precise native malformed-list adapter")
        let invalidDate = try LocalWorldState(state:.object(["divisions":.array([.object(["name":.string("League")])]),"fixtures":.array([.object(["date":.bool(false),"competition":.string("League"),"home_goals":.null])])]))
        var dateCaught = false;do { _ = try LocalCPUCompetitionDays.advanceUnmanagedLeagueWeek(world:invalidDate) } catch LocalCPUCompetitionDays.Failure.malformedFixture { dateCaught = true }
        try check(dateCaught,"precise labelled native malformed-date adapter, no PHP exception parity")
    }
    static func serializerControls() throws {
        let raw: V = .object(["1":.string("b"),"2":.string("c"),"0":.string("a")]),saved = raw
        try check(String(data:canonical(raw),encoding:.utf8) == "[\"a\",\"b\",\"c\"]","source1,2,0 canonical-list byte control")
        try check(raw == saved && raw.object != nil && raw.array == nil,"canonical bytes never normalize raw typed object")
        var eleven: [String:V] = [:]
        for i in 0...10 { eleven[String(i)] = .integer(Int64(i)) }
        try check(String(data:canonical(.object(eleven)),encoding:.utf8) == "{\"0\":0,\"1\":1,\"10\":10,\"2\":2,\"3\":3,\"4\":4,\"5\":5,\"6\":6,\"7\":7,\"8\":8,\"9\":9}","lexical0..10 is NOT natural index order")
        try check(String(data:canonical(.array((0...10).map{.integer(Int64($0))})),encoding:.utf8) == "[0,1,2,3,4,5,6,7,8,9,10]","raw lists remain natural lists")
        for key in ["00","+0","-0","1.0","1e0","-1","9223372036854775808"] {
            let object: V = .object(["0":.null,key:.integer(2)])
            try check(try canonical(object).first == 123,"noncanonical numeric string remains object: "+key)
            try check(object.object != nil,"numeric-string control retains raw object")
        }
        try check(try canonical(.object(["0":.integer(0),"2":.integer(2)])).first == 123,"sparse keys remain object")
    }
    static func hashSelfChecks(_ urls: [URL],_ contexts: [String:Context]) throws {
        var anchors = 0
        for url in urls { try autoreleasepool {
            let row = try load(url),id = try text(row,"id")
            try check(contexts[try text(row,"context_id")] != nil,"selfcheck known context")
            let input = try field(row,"input_world")
            try check(try hash(input) == text(row,"pre_world_sha256"),id+" ALL-source prehash selfcheck")
            try floatPaths(input,rows(row,"input_float_paths"))
            var previousHash = try hash(input)
            for (i,step) in try rows(row,"steps").enumerated() {
                try check(previousHash == text(step,"before_world_sha256"),id+" source hash-chain selfcheck")
                let expected = try field(step,"expected_world"),actualHash = try hash(expected)
                try check(actualHash == text(step,"world_sha256"),id+" ALL-source expected hash selfcheck")
                try floatPaths(expected,rows(step,"float_paths"))
                previousHash = actualHash;anchors += 1
                print("PASS canonical-selfcheck \(id) step\(i)");fflush(stdout)
            }
        } }
        try check(urls.count == 12 && anchors == 17,"all12/17 source hash selfchecks, even focused mode")
    }
    static func main() throws {
        guard (2...3).contains(CommandLine.arguments.count),CommandLine.arguments.count == 2 || CommandLine.arguments[2] == "--focused-retry" else { throw TestFailure.failed("Extracted full-frame directory and optional fixed --focused-retry required") }
        let focused = CommandLine.arguments.count == 3
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let contexts = try autoreleasepool { try validateContexts(root.appendingPathComponent("contexts.json")) }
        let cases = try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasPrefix("case-")}.sorted{$0.lastPathComponent < $1.lastPathComponent}
        try check(cases.count == 12,"declared12 aggregate scenarios")
        try serializerControls()
        try hashSelfChecks(cases,contexts)
        let focusedIDs: Set<String> = ["unmanaged-original-order-and-source-absences","unmanaged-no-league-nil-no-ranking","managed-advance-after-fixed-candidate-loop"]
        var nativeCases = 0,nativeAnchors = 0
        for url in cases { try autoreleasepool {
            let row = try load(url)
            let id = try text(row,"id")
            if !focused || focusedIDs.contains(id) {
                try runCase(row,contexts);nativeCases += 1;nativeAnchors += try rows(row,"steps").count
            }
        } }
        try check(!focused || nativeCases == 3 && nativeAnchors == 5,"fixed focused retry is exactly3scenarios/5native anchors")
        try adapters()
        print("PASS CPUCompetition020 \(checks) checks;\(nativeCases) native scenarios/\(nativeAnchors) anchors;ALL12/17 canonical selfchecks;focused=\(focused)")
    }
}
