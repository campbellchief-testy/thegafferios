import Foundation
import CryptoKit

public struct LocalNextFriendlyResult {
    public let world: LocalWorldState
    public let report: LocalJSONValue
    /// The actual private saved compact report; not a full public replay or a renderer input.
    public let compact: LocalJSONValue
    public let fixture: LocalJSONValue
    public let matchSeed: Int64
}

/// Bounded next-friendly orchestration, computed entirely from the supplied local world.
public enum LocalNextFriendly {
    public enum Failure: Error, Equatable { case malformedWorld, unsupportedCareerStage, unsupportedFixture, inconsistentHistory, unpreparedCompetitions, invalidDate, malformedSelection }
    public static func play(world input: LocalWorldState, fixtureIndex: Int, selection supplied: LocalMatchSelection? = nil, mode: LocalPlaybackMode = .full, catalogue: LocalCountryCatalogue) throws -> LocalNextFriendlyResult {
        let fixture = try nextFixture(input,index:fixtureIndex)
        let slot = fixtureIndex+4
        var living = LocalLivingCareer(world:input,catalogue:catalogue); try living.ensure()
        var world = try living.snapshot()
        let human = Int(world.state["human_club_key"]!.integer!), home = Int(fixture["home_club_key"]!.integer!), away = Int(fixture["away_club_key"]!.integer!)
        let previousNews = world.state["living"]?["manager_news"]?.array ?? []
        let selected: LocalMatchSelection
        if let supplied = supplied { selected = supplied }
        else { selected = try selection(try LocalSeasonSelection.selection(world:&world,clubKey:human)) }
        try LocalLineupValidator.validate(world:world,clubKey:human,starting:selected.starting,bench:selected.bench,formation:selected.formation)
        let ai = try selection(try LocalSeasonSelection.selection(world:&world,clubKey:human == home ? away : home))
        let homeSelection = controlled(human == home ? selected : ai,human:human == home), awaySelection = controlled(human == away ? selected : ai,human:human == away)
        let managedSelection = human == home ? homeSelection : awaySelection, managedSide = human == home ? "home" : "away"
        world = try applySelectionResponse(world,clubKey:human,selection:selected)
        let seed = friendlySeed(world.state["base_seed"]!.integer!,slot:slot)
        let raw = try LocalSpatialMatch.play(world:world,homeClubKey:home,awayClubKey:away,home:homeSelection,away:awaySelection,seed:seed)
        let prepared = try LocalMatchReportProjection.prepare(raw)
        var result = prepared.result.object!
        result["stadium"] = LocalStadiumPresentation.forMatch(club:world.state["clubs"]!.array![home],fixture:fixture)
        let homeLineup = try LocalMatchReportProjection.lineup(world:world,selection:homeSelection), awayLineup = try LocalMatchReportProjection.lineup(world:world,selection:awaySelection)
        var fields = world.state.object!
        let ratings = Dictionary(uniqueKeysWithValues:result["ratings"]!.array!.map{(String($0["player_key"]!.integer!),$0["rating_tenths"]!)})
        fields["last_managed_selection"] = .object(["starting":.array(selected.starting.map{.integer(Int64($0))}),"bench":.array(selected.bench.map{.integer(Int64($0))}),"ratings":.object(ratings)])
        var stored = try LocalMatchReportProjection.stored(.object(result),fixture:fixture,fixtureIndex:fixtureIndex).object!
        let players = Dictionary(uniqueKeysWithValues:fields["players"]!.array!.map{(Int($0["player_key"]!.integer!),$0)})
        let engineNames = Dictionary(uniqueKeysWithValues:managedSelection.starting.map{(String($0),players[$0]!["name"]!)})
        stored["live_management"] = .object(["side":.string(managedSide),"season":fields["calendar"]!["season"]!,"formation":.string(managedSelection.formation),"lineup":.array(managedSelection.starting.map{.integer(Int64($0))}),"bench":.array(managedSelection.bench.map{.integer(Int64($0))}),"tactics":.object(managedSelection.tactics.mapValues(LocalJSONValue.string)),"engine_names":.object(engineNames),"substitutions_used":.integer(0),"adjustments":.array([])])
        world = try LocalPostMatchDevelopment.apply(try LocalWorldState(state:.object(fields)),result:.object(result),friendly:true)
        fields = world.state.object!; fields["managed_matches_played"] = .integer(Int64(fields.matchInt("managed_matches_played")+1))
        living = LocalLivingCareer(world:try LocalWorldState(state:.object(fields)),catalogue:catalogue); try living.advanceTrialistsAfterMatch(); world = try living.snapshot()
        world = try LocalPlayerFitness.settle(world,clubKey:home,starting:homeSelection.starting,result:.object(result),side:"home")
        world = try LocalPlayerFitness.settle(world,clubKey:away,starting:awaySelection.starting,result:.object(result),side:"away")
        fields = world.state.object!; var calendar = fields["calendar"]!.object!
        calendar["friendly_results"] = .array(calendar["friendly_results"]!.array! + [.object(["home_club_key":.integer(Int64(home)),"away_club_key":.integer(Int64(away)),"home_goals":result["home_goals"]!,"away_goals":result["away_goals"]!])]); calendar["friendly_match_reports"] = .array(calendar["friendly_match_reports"]!.array! + [.object(stored)])
        calendar["tick"] = .integer(Int64(calendar.matchInt("tick")+1)); fields["calendar"] = .object(calendar)
        world = try LocalWorldState(state:.object(fields)); try LocalContractClock.advance(&world)
        living = LocalLivingCareer(world:world,catalogue:catalogue); try living.processExpiredContracts(); world = try living.snapshot()
        let matchWeek = try seasonWeek(world,date:fixture["date"]!.string!), nextWeek = try nextWeek(world,completed:matchWeek)
        fields = world.state.object!; calendar = fields["calendar"]!.object!; calendar["week"] = .integer(Int64(nextWeek)); fields["calendar"] = .object(calendar); fields.removeValue(forKey:"active_fixture_index"); world = try LocalWorldState(state:.object(fields))
        var report = try LocalMatchReportProjection.publicReport(prepared,result:.object(result),mode:mode).object!
        report["lineups"] = .object(["home":homeLineup,"away":awayLineup]); report["formations"] = .object(["home":.string(homeSelection.formation),"away":.string(awaySelection.formation)]); report["tactics"] = .object(["home":.object(homeSelection.tactics.mapValues(LocalJSONValue.string)),"away":.object(awaySelection.tactics.mapValues(LocalJSONValue.string))])
        report["playback_mode"] = .string(mode.rawValue); report["fixture_index"] = .integer(Int64(fixtureIndex)); report["fixture_date"] = fixture["date"]!; report["competition"] = fixture["competition"]!; report["competition_round"] = fixture["round"]!
        for key in ["competition_leg","aggregate_context","aggregate","tie_resolved_by","cup_winner","cup_progression","season_finance","season_review","final_league_position","expected_league_position","division_size","relegation_places","board_review"] { report[key] = .null }
        for key in ["neutral_final","cup_final","season_advanced","season_completed","final_league_game"] { report[key] = .bool(false) }
        report["home_team_strength"] = result["diagnostics"]!["home"]!["raw_total"]!; report["away_team_strength"] = result["diagnostics"]!["away"]!["raw_total"]!
        report["match_week"] = .integer(Int64(matchWeek)); report["next_week"] = .integer(Int64(nextWeek)); report["manager_news"] = .array((world.state["living"]?["manager_news"]?.array ?? []).filter{!previousNews.contains($0)}); report["season_narrative"] = world.state["living"]?["narrative"]?["current"] ?? .null
        return LocalNextFriendlyResult(world:world,report:.object(report),compact:.object(stored),fixture:fixture,matchSeed:seed)
    }
    private static func controlled(_ s: LocalMatchSelection, human: Bool) -> LocalMatchSelection {
        LocalMatchSelection(starting:s.starting,bench:s.bench,formation:s.formation,mentality:s.mentality,tactics:LocalTeamTactics.normalize(s.tactics),individualTactics:s.individualTactics,plannedSubstitutions:s.plannedSubstitutions,userControlled:human,compactFrames:true)
    }
    private static func selection(_ value: LocalJSONValue) throws -> LocalMatchSelection {
        guard let v = value.object, let starting = v["starting"]?.array, let bench = v["bench"]?.array, let formation = v["formation"]?.string else { throw Failure.malformedSelection }
        let start = starting.compactMap{$0.integer.map(Int.init)}, substitutes = bench.compactMap{$0.integer.map(Int.init)}
        guard start.count == starting.count && substitutes.count == bench.count else { throw Failure.malformedSelection }
        var individual: [Int:[String:String]] = [:]
        for (key,value) in v["individual_tactics"]?.object ?? [:] { guard let index = Int(key), let t = value.object else { throw Failure.malformedSelection }; individual[index] = t.compactMapValues(\.string) }
        return LocalMatchSelection(starting:start,bench:substitutes,formation:formation,mentality:v.matchString("mentality",default:"balanced"),tactics:(v["tactics"]?.object ?? [:]).compactMapValues(\.string),individualTactics:individual,plannedSubstitutions:v["planned_substitutions"]?.array ?? [])
    }
    // Bounded duplication keeps the selected first-only app rules and their identity unchanged.
    private static func friendlySeed(_ base: Int64, slot: Int) -> Int64 { let bytes = Array(SHA256.hash(data:Data("\(base):friendly:\(slot)".utf8))); return Int64(bytes[0]) | Int64(bytes[1]) << 8 }
    private static func nextFixture(_ world: LocalWorldState, index: Int) throws -> LocalJSONValue {
        guard [-3,-2,-1].contains(index) else { throw Failure.unsupportedFixture }
        let slot = index+4
        guard let state = world.state.object, state["base_seed"]?.integer != nil,
              let clubs = state["clubs"]?.array, let fixtures = state["fixtures"]?.array, !fixtures.isEmpty,
              let calendar = state["calendar"]?.object, let opponents = calendar["friendly_opponents"]?.array, opponents.count == 4,
              let human = state["human_club_key"]?.integer, human >= 0, human < Int64(clubs.count),
              let start = fixtures.first?["date"]?.string,
              let results = calendar["friendly_results"]?.array, let reports = calendar["friendly_match_reports"]?.array else { throw Failure.malformedWorld }
        guard calendar["season"] == .integer(1), calendar["tick"] == .integer(Int64(slot)),
              state["managed_matches_played"] == .integer(Int64(slot)),
              let stage = calendar["stage"]?.string, !["close-season","preseason-weeks"].contains(stage),
              !fixtures.contains(where:{$0["home_goals"] != .null || $0["away_goals"] != .null}) else { throw Failure.unsupportedCareerStage }
        guard results.count == slot, reports.count == slot else { throw Failure.inconsistentHistory }
        for opponent in opponents {
            guard let key = opponent.integer, key >= 0, key < Int64(clubs.count), key != human,
                  clubs[Int(key)]["name"]?.string != nil else { throw Failure.malformedWorld }
        }
        guard clubs[Int(human)]["name"]?.string != nil else { throw Failure.malformedWorld }
        // Validate the entire retained prefix structurally. This does not authenticate historical bytes.
        for i in 0..<slot {
            let home = i%2 == 0 ? human : opponents[i].integer!, away = i%2 == 0 ? opponents[i].integer! : human
            let r = results[i], report = reports[i]
            guard let resultFields = r.object, Set(resultFields.keys) == ["home_club_key","away_club_key","home_goals","away_goals"],
                  r["home_club_key"] == .integer(home), r["away_club_key"] == .integer(away),
                  let hg = r["home_goals"]?.integer, hg >= 0, let ag = r["away_goals"]?.integer, ag >= 0,
                  report["home_club"] == clubs[Int(home)]["name"], report["away_club"] == clubs[Int(away)]["name"],
                  report["home_goals"] == .integer(hg), report["away_goals"] == .integer(ag),
                  report["fixture_index"] == .integer(Int64(i-4)), report["competition"] == .string("Pre-season friendly"),
                  report["competition_round"] == .integer(Int64(i+1)), report["fixture_date"] == .string(try shiftedDate(start,days:-(4-i)*7)),
                  report["report_version"] == .integer(2), report["frames"] == nil,
                  report["timeline"]?.array != nil, report["ratings"]?.array != nil,
                  report["live_management"]?["side"] == .string(i%2 == 0 ? "home" : "away"),
                  report["live_management"]?["season"] == .integer(1),
                  report["live_management"]?["lineup"]?.array?.count == 11,
                  report["live_management"]?["bench"]?.array != nil else { throw Failure.inconsistentHistory }
        }
        // Consume initialized competitions, never regenerate/reset them to repair a save.
        guard let cups = state["cups"]?.object, let europe = state["european_competitions"]?.object,
              Set(cups.keys) == ["FA Cup","League Cup"], Set(europe.keys) == ["European Cup","Cup Winners' Cup","UEFA Cup"] else { throw Failure.unpreparedCompetitions }
        for (name,c) in cups.merging(europe,uniquingKeysWith:{$1}) {
            guard c["winner"] == .null, let indexes = c["fixture_indexes"]?.array, !indexes.isEmpty else { throw Failure.unpreparedCompetitions }
            for index in indexes { guard let i = index.integer, i >= 0, i < Int64(fixtures.count), fixtures[Int(i)]["competition"] == .string(name), fixtures[Int(i)]["home_goals"] == .null else { throw Failure.unpreparedCompetitions } }
        }
        let home = slot%2 == 0 ? human : opponents[slot].integer!, away = slot%2 == 0 ? opponents[slot].integer! : human
        return .object(["competition":.string("Pre-season friendly"),"round":.integer(Int64(slot+1)),"date":.string(try shiftedDate(start,days:-(4-slot)*7)),"home_club_key":.integer(home),"away_club_key":.integer(away),"home_goals":.null,"away_goals":.null])
    }
    private static func date(_ raw: String) throws -> Date {
        let f = DateFormatter(); f.locale = Locale(identifier:"en_US_POSIX"); f.calendar = Calendar(identifier:.gregorian); f.timeZone = TimeZone(secondsFromGMT:0); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        guard let date = f.date(from:raw), f.string(from:date) == raw else { throw Failure.invalidDate }; return date
    }
    private static func shiftedDate(_ raw: String, days: Int) throws -> String {
        let start = try date(raw); var c = Calendar(identifier:.gregorian); c.timeZone = TimeZone(secondsFromGMT:0)!
        let d = c.date(byAdding:.day,value:days,to:start)!, parts = c.dateComponents([.year,.month,.day],from:d)
        return String(format:"%04d-%02d-%02d",parts.year!,parts.month!,parts.day!)
    }
    private static func seasonWeek(_ world: LocalWorldState, date raw: String) throws -> Int {
        let start = try date(shiftedDate(world.state["fixtures"]!.array![0]["date"]!.string!,days:-28)), target = try date(raw)
        let days = Int(target.timeIntervalSince(start)/86400); return max(1,min(52,max(0,days)/7+1))
    }
    private static func nextWeek(_ world: LocalWorldState, completed: Int) throws -> Int {
        let state = world.state.object!, fixtures = state["fixtures"]!.array!, calendar = state["calendar"]!.object!, human = state["human_club_key"]!.integer!, results = calendar["friendly_results"]!.array!
        var dates: [String] = []
        for slot in (calendar["friendly_opponents"]!.array!).indices where slot >= results.count { dates.append(try shiftedDate(fixtures[0]["date"]!.string!,days:-(4-slot)*7)) }
        for f in fixtures where f["home_goals"] == .null {
            let competition = f["competition"]?.string ?? "", final = f["is_final"] == .bool(true) && (competition == "European Cup" || (["FA Cup","League Cup"].contains(competition) && f["round"] == .integer(7)))
            if f["home_club_key"] == .integer(human) || f["away_club_key"] == .integer(human) || final { dates.append(f["date"]!.string!) }
        }
        guard let next = dates.sorted().first else { return min(52,completed+1) }; return try seasonWeek(world,date:next)
    }
    private static func applySelectionResponse(_ world: LocalWorldState, clubKey: Int, selection: LocalMatchSelection) throws -> LocalWorldState {
        guard let previous = world.state["last_managed_selection"]?.object else { return world }
        let starting = Set(previous["starting"]?.array?.compactMap(\.integer) ?? []), bench = Set(selection.bench.map(Int64.init)); var fields = world.state.object!
        fields["players"] = .array(fields["players"]!.array!.map { value in
            var p = value.object!; let key = p["player_key"]!.integer!
            guard p.matchInt("club_key") == clubKey, starting.contains(key), bench.contains(key) else { return value }
            let confidence = p.matchInt("confidence"), prior = previous["ratings"]?[String(key)]?.integer
            if confidence >= 230 { p["confidence"] = .integer(Int64(min(204,confidence-35))) }
            else if confidence < 115, let rating = prior, rating < 60 { p["confidence"] = .integer(Int64(min(159,confidence+15))) }
            else { return value }
            p["skill"] = .string(LocalWorldPlayers.skill(LocalMatchSkills.observedRating(p.matchInt("ability"),assessmentSeed:p.matchInt("assessment_seed"),skillIndex:0,form:p.matchInt("form"),confidence:p.matchInt("confidence"))))
            return .object(p)
        })
        return try LocalWorldState(state:.object(fields))
    }
}
