import Foundation

@main struct FirstFriendlyTests {
    static var checks = 0
    enum Failure: Error { case failed(String) }
    static func check(_ condition: @autoclosure () throws -> Bool, _ label: String) throws { guard try condition() else { throw Failure.failed(label) }; checks += 1 }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        switch (actual,expected) {
        case let (.object(a),.object(b)):
            try check(Set(a.keys) == Set(b.keys),"keys \(path) actual-only \(Set(a.keys).subtracting(b.keys).sorted()) expected-only \(Set(b.keys).subtracting(a.keys).sorted())")
            for key in b.keys.sorted() { try compare(a[key]!,b[key]!,path+"."+key) }
        case let (.array(a),.array(b)):
            try check(a.count == b.count,"count \(path) \(a.count) != \(b.count)")
            for i in b.indices { try compare(a[i],b[i],path+"[\(i)]") }
        default:try check(actual == expected,"value \(path): \(actual) != \(expected)")
        }
    }
    static func rejects(_ label: String, _ work: () throws -> Void) throws { do { try work() } catch { checks += 1; return }; throw Failure.failed("accepted \(label)") }
    static func sourceSelection(_ v: LocalJSONValue) -> LocalMatchSelection {
        let x = v.object!; var individual: [Int:[String:String]] = [:]
        for (key,value) in x["individual_tactics"]?.object ?? [:] { individual[Int(key)!] = value.object!.compactMapValues(\.string) }
        return LocalMatchSelection(starting:x["starting"]!.array!.map{Int($0.integer!)},bench:x["bench"]!.array!.map{Int($0.integer!)},formation:x["formation"]!.string!,mentality:x.matchString("mentality",default:"balanced"),tactics:(x["tactics"]?.object ?? [:]).compactMapValues(\.string),individualTactics:individual,plannedSubstitutions:x["planned_substitutions"]?.array ?? [],userControlled:x["user_controlled"] == .bool(true),compactFrames:x["compact_frames"] == .bool(true))
    }
    static func generated(_ config: LocalJSONValue, bundle: GameDataBundle) throws -> LocalWorldState {
        var overrides: [String:LocalJSONValue] = [:]
        for row in config["metadata_overrides"]?.array ?? [] { overrides[row["target_id"]!.string!] = row["payload"]! }
        return try LocalWorldFactory(bundle:bundle).create(baseSeed:config["base_seed"]!.integer!,humanClubName:config["human_club_name"]!.string!,country:config["country"]!.string!,clubOverrides:overrides)
    }
    static func guardControls(world: LocalWorldState, catalogue: LocalCountryCatalogue) throws {
        var selectedWorld = world
        let selected = sourceSelection(try LocalSeasonSelection.selection(world:&selectedWorld,clubKey:Int(world.state["human_club_key"]!.integer!)))
        let invalid = LocalMatchSelection(starting:selected.starting,bench:[selected.starting[0]],formation:selected.formation)
        for reports: LocalJSONValue? in [nil,.null,.array([])] {
            var fields = world.state.object!, calendar = fields["calendar"]!.object!
            calendar["friendly_match_reports"] = reports; fields["calendar"] = .object(calendar)
            let candidate = try LocalWorldState(state:.object(fields)), bytes = try candidate.encoded()
            do { _ = try LocalFirstFriendly.play(world:candidate,selection:invalid,catalogue:catalogue); throw Failure.failed("invalid XI accepted") }
            catch LocalLineupValidator.Failure.duplicatePlayer { checks += 1 }
            try check(candidate.encoded() == bytes,"allowed optional report guard input unchanged")
        }
        for key in ["friendly_match_reports","friendly_results"] {
            var fields = world.state.object!, calendar = fields["calendar"]!.object!
            calendar[key] = .array([.object(["existing":.bool(true)])]); fields["calendar"] = .object(calendar)
            do { _ = try LocalFirstFriendly.play(world:try LocalWorldState(state:.object(fields)),selection:invalid,catalogue:catalogue); throw Failure.failed("prior result/report accepted") }
            catch LocalFirstFriendly.Failure.firstFriendlyAlreadyPlayed { checks += 1 }
        }
    }
    static func main() { do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let args = CommandLine.arguments, bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:args[1])), catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:args[2]))
        if args.last == "--guards-only" {
            let fresh = try LocalWorldFactory(bundle:bundle).create(baseSeed:48115,humanClubName:"Local New Result FC")
            try guardControls(world:fresh,catalogue:catalogue)
            print("PASS \(checks) focused optional-report/prior-result guard checks")
            return
        }
        let data = try Data(contentsOf:URL(fileURLWithPath:args[3]))
        try check(GameDataBundle.hash(data) == "4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7","exact independent actual full D capture")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:67_108_864)
        var count = 0
        for record in oracle["cases"]!.array! {
            let id = record["id"]!.string!, fresh = try generated(record["input"]!,bundle:bundle)
            try check(GameDataBundle.hash(fresh.state.encoded()) == record["base_world_sha256"]!.string!,"fresh native world \(id)")
            var fields = fresh.state.object!, players = fields["players"]!.array!
            for mutation in record["declared_mutations"]!.array! { let key = mutation["player_key"]!.integer!, i = players.firstIndex{$0["player_key"]?.integer == key}!; var p = players[i].object!, c = p["contract"]!.object!; c["expires_tick"] = mutation["contract_expires_tick"]!; p["contract"] = .object(c); players[i] = .object(p) }
            fields["players"] = .array(players); let before = try LocalWorldState(state:.object(fields)), original = try before.encoded()
            try check(GameDataBundle.hash(before.state.encoded()) == record["pre_world_sha256"]!.string!,"actual declared input \(id)")
            // No expected selection/result is passed into the production coordinator.
            let actual = try LocalFirstFriendly.play(world:before,catalogue:catalogue)
            try compare(actual.fixture,record["fixture"]!,id+".fixture")
            try check(actual.matchSeed == record["match_seed"]!.integer!,"internally derived source seed \(id)")
            try compare(actual.world.state,record["expected_post_match_world"]!,id+".postmatch")
            try check(GameDataBundle.hash(actual.world.state.encoded()) == record["post_match_sha256"]!.string!,"entire postmatch canonical \(id)")
            try compare(actual.report,record["expected_report"]!,id+".public")
            try check(GameDataBundle.hash(actual.report.encoded()) == record["report_sha256"]!.string!,"entire public canonical \(id)")
            try compare(actual.compact,record["expected_post_match_world"]!["calendar"]!["friendly_match_reports"]!.array![0],id+".compact")
            try check(actual.compact["frames"] == nil && actual.compact["report_version"] == .integer(2),"saved compact has no frames")
            try check(actual.world.state["cups"] == before.state["cups"] && actual.world.state["european_competitions"] == before.state["european_competitions"],"cup/Europe state preserved, not factory-reset")
            try check(before.encoded() == original,"input value unchanged")
            try rejects("repeat first friendly") { _ = try LocalFirstFriendly.play(world:actual.world,catalogue:catalogue) }
            count += 1; print("PASS actual \(id) complete postmatch/full public/compact")
        }
        try check(count == 3,"all three complete D postmatch cases")
        let cdata = try Data(contentsOf:URL(fileURLWithPath:args[4]))
        try check(GameDataBundle.hash(cdata) == "df2bd09e710a30eb44897cc2508e394c98ed44190f440ccd712df1c2310c0928","exact actual C projection capture")
        let c = try LocalJSONValue.decode(cdata,maximumBytes:16_777_216)
        var worlds: [String:LocalWorldState] = [:]
        for row in c["worlds"]!.array! { worlds[row["id"]!.string!] = try generated(row["input"]!,bundle:bundle) }
        var projections = 0
        for record in c["cases"]!.array! where record["expected_public"] != .null {
            let world = worlds[record["world_id"]!.string!]!, home = sourceSelection(record["home_selection"]!), away = sourceSelection(record["away_selection"]!), homeKey = Int(record["home_club_key"]!.integer!), awayKey = Int(record["away_club_key"]!.integer!)
            let raw = try LocalSpatialMatch.play(world:world,homeClubKey:homeKey,awayClubKey:awayKey,home:home,away:away,seed:record["match_seed"]!.integer!)
            let prepared = try LocalMatchReportProjection.prepare(raw); var result = prepared.result.object!
            let fixture = LocalJSONValue.object(["competition":.string("Pre-season friendly"),"round":.integer(1),"date":.string("2026-07-11")])
            result["stadium"] = LocalStadiumPresentation.forMatch(club:world.state["clubs"]!.array![homeKey],fixture:fixture)
            let compact = try LocalMatchReportProjection.stored(.object(result),fixture:fixture,fixtureIndex:-4)
            try compare(compact,record["expected_compact"]!,record["id"]!.string!+".pureCompact")
            var publicReport = try LocalMatchReportProjection.publicReport(prepared,result:.object(result),mode:.full).object!
            publicReport["lineups"] = .object(["home":try LocalMatchReportProjection.lineup(world:world,selection:home),"away":try LocalMatchReportProjection.lineup(world:world,selection:away)])
            publicReport["formations"] = .object(["home":.string(home.formation),"away":.string(away.formation)]); publicReport["tactics"] = .object(["home":.object(home.tactics.mapValues(LocalJSONValue.string)),"away":.object(away.tactics.mapValues(LocalJSONValue.string))])
            publicReport["playback_mode"] = .string("full"); publicReport["fixture_index"] = .integer(-4); publicReport["fixture_date"] = fixture["date"]!; publicReport["competition"] = fixture["competition"]!; publicReport["competition_round"] = fixture["round"]!
            try compare(.object(publicReport),record["expected_public"]!,record["id"]!.string!+".purePublic")
            // Exercise each mode on the generated real timeline, retaining the same full frames.
            for mode in LocalPlaybackMode.allCases {
                let projected = try LocalMatchReportProjection.publicReport(prepared,result:.object(result),mode:mode)
                let expected = LocalTimelineProjector.forMode(result["timeline"]!.array!,mode:mode == .instant ? .keyActions : mode)
                try check(projected["timeline"]?.array?.count == expected.count,"actual source mode count \(mode)")
                try check(projected["frames"] == publicReport["frames"],"mode never fabricates/drops full replay frames")
                try check(projected["timeline"]!.array!.allSatisfy{$0["commentary"]?.string != nil && $0["player_key"] == nil},"public commentary/private-key boundary")
            }
            projections += 1
        }
        try check(projections == 2,"both actual full/packed and planned/personal projection cases")
        var fresh = try LocalWorldFactory(bundle:bundle).create(baseSeed:48115,humanClubName:"Local New Result FC")
        var fields = fresh.state.object!; fields["future_private_state"] = .object(["seed":.integer(Int64.min),"notes":.array([.bool(true),.null])]); fresh = try LocalWorldState(state:.object(fields))
        let first = try LocalFirstFriendly.play(world:fresh,catalogue:catalogue), again = try LocalFirstFriendly.play(world:fresh,catalogue:catalogue)
        try check(first.world == again.world && first.report == again.report,"new seed deterministic actual computation")
        try check(first.world.state["future_private_state"] == fields["future_private_state"],"unknown private fields/Int64 preserved")
        fields.removeValue(forKey:"cups"); let unprepared = try LocalWorldState(state:.object(fields))
        try rejects("missing competitions not factory reinitialized") { _ = try LocalFirstFriendly.play(world:unprepared,catalogue:catalogue) }
        fields = fresh.state.object!; var calendar = fields["calendar"]!.object!; calendar["stage"] = .string("preseason-weeks"); fields["calendar"] = .object(calendar)
        try rejects("summer preseason not bypassed") { _ = try LocalFirstFriendly.play(world:try LocalWorldState(state:.object(fields)),catalogue:catalogue) }
        var selectionWorld = fresh; let native = sourceSelection(try LocalSeasonSelection.selection(world:&selectionWorld,clubKey:Int(fresh.state["human_club_key"]!.integer!)))
        let invalid = LocalMatchSelection(starting:native.starting,bench:[native.starting[0]],formation:native.formation)
        try rejects("invalid overlapping selection before simulation") { _ = try LocalFirstFriendly.play(world:fresh,selection:invalid,catalogue:catalogue) }
        try guardControls(world:fresh,catalogue:catalogue)
        print("PASS \(checks) first-friendly checks; three full postmatch worlds/reports, two actual public+compact projections, fresh seed controls")
    }
}
