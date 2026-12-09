import Foundation

/// The two CPU matchday entry points of immutable PHP SeasonEngine, not season orchestration.
/// Every reached dependency runs real local rules. A throw publishes no partial caller world.
public enum LocalCPUCompetitionDays {
    public enum Failure: Error { case malformedWorld, malformedFixture, malformedSelection, malformedResult }
    private typealias V = LocalJSONValue
    private static func integer(_ v: V?) throws -> Int {
        guard let n = v?.integer,let value = Int(exactly:n) else { throw Failure.malformedWorld };return value
    }
    private static func fixtures(_ world: LocalWorldState) throws -> [V] {
        guard let rows = world.state["fixtures"]?.array,rows.allSatisfy({$0.object != nil}) else { throw Failure.malformedWorld };return rows
    }
    private static func date(_ fixture: V) throws -> String {
        guard let value = fixture["date"]?.string else { throw Failure.malformedFixture };return value
    }
    private static func score(_ fixture: V) throws -> V {
        guard let value = fixture["home_goals"] else { throw Failure.malformedFixture };return value
    }
    private static func clubs(_ fixture: V) throws -> (Int,Int) {
        try (integer(fixture["home_club_key"]),integer(fixture["away_club_key"]))
    }
    private static func truth(_ v: V?) -> Bool {
        guard let v = v else { return false }
        switch v {
        case .null:return false
        case .bool(let b):return b
        case .integer(let n):return n != 0
        case .number(let n):return n != 0
        case .string(let s):return !s.isEmpty && s != "0"
        case .array(let a):return !a.isEmpty
        case .object(let o):return !o.isEmpty
        }
    }
    private static func field(_ world: LocalWorldState,_ name: String,_ value: V?) throws -> LocalWorldState {
        guard var state = world.state.object else { throw Failure.malformedWorld };state[name] = value
        return try LocalWorldState(state:.object(state))
    }
    /// Source selector returns six exact fields. Only its empty PHP [] is an empty individual map.
    private static func selection(_ value: V) throws -> LocalMatchSelection {
        guard let map = value.object,Set(map.keys) == ["starting","bench","formation","mentality","tactics","individual_tactics"],
              let starting = map["starting"]?.array,let bench = map["bench"]?.array,
              let formation = map["formation"]?.string,let mentality = map["mentality"]?.string,
              let tactics = map["tactics"]?.object else { throw Failure.malformedSelection }
        func ids(_ values: [V]) throws -> [Int] {
            try values.map { guard let n = $0.integer,let i = Int(exactly:n) else { throw Failure.malformedSelection };return i }
        }
        func strings(_ map: [String:V]) throws -> [String:String] {
            try map.mapValues { guard let text = $0.string else { throw Failure.malformedSelection };return text }
        }
        let rawIndividual: [String:V]
        if map["individual_tactics"] == .array([]) { rawIndividual = [:] }
        else if let object = map["individual_tactics"]?.object { rawIndividual = object }
        else { throw Failure.malformedSelection }
        var individual: [Int:[String:String]] = [:]
        for (key,row) in rawIndividual {
            guard let index = Int(key),String(index) == key,let fields = row.object else { throw Failure.malformedSelection }
            individual[index] = try strings(fields)
        }
        return try LocalMatchSelection(starting:ids(starting),bench:ids(bench),formation:formation,mentality:mentality,tactics:strings(tactics),individualTactics:individual)
    }
    private static func winner(_ fixture: V,_ result: V) throws -> V {
        if !truth(fixture["knockout"]) { return .null }
        guard let home = result["home_goals"]?.integer,let away = result["away_goals"]?.integer else { throw Failure.malformedResult }
        let pair = try clubs(fixture)
        if home > away { return .integer(Int64(pair.0)) }
        if away > home { return .integer(Int64(pair.1)) }
        return .integer(Int64(result["penalties"]?["winner"] == .string("home") ? pair.0 : pair.1))
    }
    private static func saveScore(_ world: LocalWorldState,index: Int,result: V,managedWinner: V?) throws -> LocalWorldState {
        var rows = try fixtures(world)
        guard rows.indices.contains(index),var fixture = rows[index].object,
              let home = result["home_goals"]?.integer,let away = result["away_goals"]?.integer else { throw Failure.malformedResult }
        fixture["home_goals"] = .integer(home);fixture["away_goals"] = .integer(away)
        // nil means no assignment at all; explicit .null is the managed nonknockout assignment.
        if let managedWinner = managedWinner { fixture["winner_club_key"] = managedWinner }
        rows[index] = .object(fixture)
        return try field(world,"fixtures",.array(rows))
    }
    private static func rank(_ world: LocalWorldState) throws -> LocalWorldState {
        guard let divisions = world.state["divisions"]?.array,var tables = world.state["tables"] else { throw Failure.malformedWorld }
        try LocalCompetitiveRecordSupport.rank(&tables,divisions:divisions)
        return try field(world,"tables",tables)
    }
    public static func completePlayedMatchdays(world input: LocalWorldState,humanClubKey: Int) throws -> LocalWorldState {
        try completePlayedMatchdays(state:LocalDomesticCupState.canonicalInput(world:input),humanClubKey:humanClubKey).world
    }
    public static func completePlayedMatchdays(state input: LocalDomesticCupState,humanClubKey: Int) throws -> LocalDomesticCupState {
        let initialized = try LocalDomesticCupRuntime.ensureInitialDraws(state:input)
        var world = initialized.world
        let original = try fixtures(world)
        var playedDates: [String] = []
        for fixture in original {
            if try score(fixture) == .null { continue }
            let pair = try clubs(fixture)
            if pair.0 == humanClubKey || pair.1 == humanClubKey { playedDates.append(try date(fixture)) }
        }
        guard let cutoff = playedDates.max(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}) else { return try LocalDomesticCupState(world:world,cupOrder:initialized.cupOrder) }
        var indexes: [Int] = []
        for (index,fixture) in original.enumerated() {
            if try score(fixture) != .null { continue }
            let fixtureDate = try date(fixture)
            if cutoff.utf8.lexicographicallyPrecedes(fixtureDate.utf8) { continue }
            if try LocalDomesticCupRuntime.isWatchableFinal(fixture:fixture) { continue }
            let pair = try clubs(fixture)
            if pair.0 == humanClubKey || pair.1 == humanClubKey { continue }
            indexes.append(index)
        }
        indexes.sort { left,right in
            let a = original[left]["date"]!.string!,b = original[right]["date"]!.string!
            return a == b ? left < right : a.utf8.lexicographicallyPrecedes(b.utf8)
        }
        for index in indexes {
            let current = try fixtures(world),fixture = current[index]
            if try score(fixture) != .null { continue }
            let pair = try clubs(fixture)
            world = try field(world,"active_fixture_index",.integer(Int64(index)))
            let home = try selection(LocalSeasonSelection.selection(world:&world,clubKey:pair.0))
            let away = try selection(LocalSeasonSelection.selection(world:&world,clubKey:pair.1))
            let seed = SeededRandom.named(baseSeed:Int64(try integer(world.state["base_seed"])),stream:"league-\(index)").state
            let result = try LocalCompatibilityMatch.play(world:world,homeClubKey:pair.0,awayClubKey:pair.1,home:home,away:away,seed:Int64(seed),knockout:truth(fixture["knockout"]))
            world = try LocalPlayerFitness.settle(world,clubKey:pair.0,starting:home.starting,result:result,side:"home")
            world = try LocalPlayerFitness.settle(world,clubKey:pair.1,starting:away.starting,result:result,side:"away")
            world = try saveScore(world,index:index,result:result,managedWinner:winner(fixture,result))
            world = try LocalCompetitiveRecord.record(world:world,fixtureIndex:index,result:result,rankTables:false)
            world = try field(world,"active_fixture_index",nil)
        }
        let advanced = try LocalDomesticCupRuntime.advanceCompletedRounds(state:LocalDomesticCupState(world:world,cupOrder:initialized.cupOrder))
        return try LocalDomesticCupState(world:rank(advanced.world),cupOrder:advanced.cupOrder)
    }
    public static func advanceUnmanagedLeagueWeek(world input: LocalWorldState) throws -> (world:LocalWorldState,date:String?) {
        guard let divisions = input.state["divisions"]?.array else { throw Failure.malformedWorld }
        let names = try divisions.map { division -> V in guard let name = division["name"]?.string else { throw Failure.malformedWorld };return .string(name) }
        let original = try fixtures(input)
        var dates: [String] = []
        for fixture in original where try score(fixture) == .null && names.contains(fixture["competition"] ?? .null) { dates.append(try date(fixture)) }
        guard let earliest = dates.min(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}) else { return (input,nil) }
        var world = input
        // Deliberately preserve original fixture-array order, including the human club.
        for (index,fixture) in original.enumerated() {
            if try date(fixture) != earliest || score(fixture) != .null || !names.contains(fixture["competition"] ?? .null) { continue }
            let pair = try clubs(fixture)
            world = try field(world,"active_fixture_index",.integer(Int64(index)))
            let home = try selection(LocalSeasonSelection.selection(world:&world,clubKey:pair.0))
            let away = try selection(LocalSeasonSelection.selection(world:&world,clubKey:pair.1))
            let seed = SeededRandom.named(baseSeed:Int64(try integer(world.state["base_seed"])),stream:"unemployed-\(index)").state
            let result = try LocalCompatibilityMatch.play(world:world,homeClubKey:pair.0,awayClubKey:pair.1,home:home,away:away,seed:Int64(seed))
            world = try saveScore(world,index:index,result:result,managedWinner:nil)
            world = try LocalCompetitiveRecord.record(world:world,fixtureIndex:index,result:result,rankTables:false)
            world = try field(world,"active_fixture_index",nil)
        }
        return (try rank(world),earliest)
    }
}
