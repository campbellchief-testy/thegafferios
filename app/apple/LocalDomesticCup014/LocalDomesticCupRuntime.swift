import Foundation

/// Cup traversal order is source state, independent of dictionary storage order.
public struct LocalDomesticCupState {
    public let world: LocalWorldState
    public let cupOrder: [String]
    public init(world: LocalWorldState, cupOrder: [String]) throws {
        let value = world.state["cups"], keys: Set<String>
        if value == nil || value == .null { keys = [] }
        else if let rows = value?.object { keys = Set(rows.keys) }
        else if let rows = value?.array {
            let natural = rows.indices.map(String.init)
            guard cupOrder == natural else { throw LocalDomesticCupRuntime.Failure.invalidCupOrder }
            keys = Set(natural)
        } else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        guard cupOrder.count == Set(cupOrder).count, Set(cupOrder) == keys else { throw LocalDomesticCupRuntime.Failure.invalidCupOrder }
        self.world = world; self.cupOrder = cupOrder
    }
    /// Adapter for canonical-reopened INPUT only; never reconstruct raw order after mutation.
    public static func canonicalInput(world: LocalWorldState) throws -> Self {
        let order: [String]
        if let rows = world.state["cups"]?.object { order = rows.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) } }
        else if let rows = world.state["cups"]?.array { order = rows.indices.map(String.init) }
        else { order = [] }
        return try Self(world:world,cupOrder:order)
    }
}

/// Pure port of PHP3bb CupScheduler. No match simulation or account/clock/weekly authority.
public enum LocalDomesticCupRuntime {
    public enum Failure: Error { case malformedWorld, malformedFixture, unsupportedCompetition, invalidCupOrder }
    private typealias S = LocalDomesticCupSupport
    private static let dates = [
        "FA Cup":["10-14","11-04","12-02","12-23","01-13","02-10","03-06"],
        "League Cup":["08-12","08-19","09-09","09-30","10-21","11-11","11-25"]
    ]
    public static func refreshEntryRounds(world: LocalWorldState) throws -> LocalWorldState {
        try refreshEntryRounds(state:LocalDomesticCupState.canonicalInput(world:world)).world
    }
    public static func ensureInitialDraws(world: LocalWorldState) throws -> LocalWorldState {
        try ensureInitialDraws(state:LocalDomesticCupState.canonicalInput(world:world)).world
    }
    public static func advanceCompletedRounds(world: LocalWorldState) throws -> LocalWorldState {
        try advanceCompletedRounds(state:LocalDomesticCupState.canonicalInput(world:world)).world
    }
    public static func refreshEntryRounds(state: LocalDomesticCupState) throws -> LocalDomesticCupState {
        var work = try S(state.world), order = state.cupOrder
        try refresh(&work,&order)
        return try LocalDomesticCupState(world:work.world(),cupOrder:order)
    }
    public static func ensureInitialDraws(state: LocalDomesticCupState) throws -> LocalDomesticCupState {
        var work = try S(state.world), order = state.cupOrder
        try ensure(&work,&order)
        return try LocalDomesticCupState(world:work.world(),cupOrder:order)
    }
    public static func advanceCompletedRounds(state: LocalDomesticCupState) throws -> LocalDomesticCupState {
        var work = try S(state.world), order = state.cupOrder
        try ensure(&work,&order)
        for name in order {
            var cup = try work.cup(name)
            let indexes = try S.integers(cup["fixture_indexes"])
            if cup["winner"] != nil && cup["winner"] != .null || indexes.isEmpty { continue }
            let fixtures = try indexes.map { try work.fixture($0) }
            // Source deliberately tests home_goals only; do not require away score truthiness.
            if fixtures.contains(where:{ $0["home_goals"] == .null }) { continue }
            var participants = try fixtures.map { try S.integer($0["winner_club_key"]) }
            participants += try S.integers(cup["byes"])
            if participants.count == 1 {
                cup["winner"] = .integer(participants[0]); cup["fixture_indexes"] = .array([])
                try work.putCup(name,cup); try work.recordCupWinner(name,participants[0]); continue
            }
            try schedule(&work,name,try S.integer(cup["current_round"])+1,participants,[])
        }
        return try LocalDomesticCupState(world:work.world(),cupOrder:order)
    }
    public static func isFinal(fixture: LocalJSONValue) throws -> Bool {
        guard let fields = fixture.object else { throw Failure.malformedFixture }
        guard fields["competition"] == nil || fields["competition"] == .null || fields["competition"]?.string != nil else { throw Failure.malformedFixture }
        let name = fields["competition"]?.string ?? ""
        if ["European Cup","Cup Winners' Cup","UEFA Cup"].contains(name) { return fields["is_final"] == .bool(true) }
        guard let rounds = dates[name] else { return false }
        return try S.integer(fields["round"]) == rounds.count && fields["is_final"] == .bool(true)
    }
    public static func isWatchableFinal(fixture: LocalJSONValue) throws -> Bool {
        let final = try isFinal(fixture:fixture)
        return final && !["Cup Winners' Cup","UEFA Cup"].contains(fixture["competition"]?.string ?? "")
    }
    public static func reservedRounds(world: LocalWorldState, competition: String) throws -> [LocalJSONValue] {
        guard let rounds = dates[competition] else { return [] }
        let work = try S(world)
        return try (1...rounds.count).map { .object(["round":.integer(Int64($0)),"date":.string(try date(work,competition,Int64($0)))]) }
    }
    private static func refresh(_ work: inout S, _ order: inout [String]) throws {
        var divisions: [String:[Int64]] = [:]
        for division in try S.values(work.state["divisions"]) {
            guard let name = division["name"]?.string else { throw Failure.malformedWorld }
            divisions[name] = try S.integers(division["clubs"])
        }
        let clubs = try S.values(work.state["clubs"])
        let nonleague = try clubs.filter { $0["division"] == .string("English non-league") }.map { club -> Int64 in
            guard let key = club["club_key"]?.integer else { throw Failure.malformedWorld }; return key
        }
        let englishEuro = try (divisions["Euro Super League"] ?? []).filter { key in
            try S.at(work.state["clubs"],key)["country"] == .string("England")
        }
        let premier = divisions["Premier League"] ?? []
        let entries = ["FA Cup":[nonleague,divisions["League Two"] ?? [],divisions["League One"] ?? [],divisions["Championship"] ?? [],S.unique(premier+englishEuro)],"League Cup":[divisions["League Two"] ?? [],divisions["League One"] ?? [],divisions["Championship"] ?? [],premier]]
        for name in ["FA Cup","League Cup"] {
            let value = work.state["cups"]
            var cups: [String:LocalJSONValue]
            if value == nil || value == .null { cups = [:] }
            else if let rows = value?.object { cups = rows }
            else if let rows = value?.array { cups = Dictionary(uniqueKeysWithValues:rows.enumerated().map { (String($0.offset),$0.element) }) }
            else { throw Failure.malformedWorld }
            if !order.contains(name) { order.append(name) }
            var cup = try S.object(cups[name] ?? .array([]))
            cup["entry_rounds"] = .array(entries[name]!.map { S.array($0) }); cups[name] = .object(cup); work.state["cups"] = .object(cups)
        }
    }
    private static func opening(_ work: S, _ name: String) throws -> (round:Int64,participants:[Int64],playing:[Int64],byes:[Int64]) {
        guard let roundDates = dates[name],let seed = work.state["base_seed"]?.integer else { throw Failure.unsupportedCompetition }
        let entries = try S.values(work.cup(name)["entry_rounds"])
        var participants = S.unique(try entries.flatMap { try S.integers($0) })
        var rng = SeededRandom.named(baseSeed:seed,stream:"cup-draw-"+name)
        if participants.count>1 { for i in stride(from:participants.count-1,through:1,by:-1) { participants.swapAt(i,Int(try rng.between(0,Int64(i)))) } }
        var target = 1
        while target*2 < participants.count { target *= 2 }
        let playingCount = (participants.count-target)*2
        guard playingCount>=0 else { throw Failure.malformedWorld }
        var remaining = participants.count,rounds = 0
        while remaining>1 { remaining = (remaining+1)/2;rounds += 1 }
        return (Int64(roundDates.count-rounds+1),participants,Array(participants.prefix(playingCount)),Array(participants.dropFirst(playingCount)))
    }
    private static func ensure(_ work: inout S, _ order: inout [String]) throws {
        try refresh(&work,&order)
        for name in order {
            let cup = try work.cup(name)
            if cup["fixture_indexes"] != nil && cup["fixture_indexes"] != .null {
                try repairOpening(&work,name); try repairFinal(&work,name); try repairDates(&work,name)
            } else {
                let draw = try opening(work,name); try schedule(&work,name,draw.round,draw.playing,draw.byes)
            }
        }
    }
    private static func repairOpening(_ work: inout S, _ name: String) throws {
        var cup = try work.cup(name);let indexes = try S.integers(cup["fixture_indexes"])
        if indexes.isEmpty { return }
        for i in indexes { if try work.fixture(i)["home_goals"] != .null { return } }
        let draw = try opening(work,name)
        if try S.integer(cup["current_round"]) != draw.round || indexes.count != draw.playing.count/2 { return }
        var current = try S.integers(cup["byes"] ?? .array([]))
        for i in indexes { let fixture = try work.fixture(i);current += [try S.integer(fixture["home_club_key"]),try S.integer(fixture["away_club_key"])] }
        if current.sorted() == draw.participants.sorted() { return }
        for (offset,i) in indexes.enumerated() {
            var fixture = try work.fixture(i);fixture["home_club_key"] = .integer(draw.playing[offset*2]);fixture["away_club_key"] = .integer(draw.playing[offset*2+1]);try work.putFixture(i,fixture)
        }
        cup["byes"] = S.array(draw.byes);try work.putCup(name,cup)
    }
    private static func repairFinal(_ work: inout S, _ name: String) throws {
        guard let count = dates[name]?.count else { throw Failure.unsupportedCompetition }
        var cup = try work.cup(name);let indexes = try S.integers(cup["fixture_indexes"])
        if try S.integer(cup["current_round"]) != count-1 || indexes.count != 1 { return }
        var fixture = try work.fixture(indexes[0])
        if fixture["is_final"] != .bool(true) || fixture["home_goals"] != .null { return }
        fixture["round"] = .integer(Int64(count));fixture["date"] = .string(try date(work,name,Int64(count)));try work.putFixture(indexes[0],fixture)
        cup["current_round"] = .integer(Int64(count));var rounds = try S.object(cup["rounds"] ?? .array([]));rounds.removeValue(forKey:String(count-1));rounds[String(count)] = S.array(indexes);cup["rounds"] = .object(rounds);try work.putCup(name,cup)
    }
    private static func repairDates(_ work: inout S, _ name: String) throws {
        let cup = try work.cup(name),indexes = try S.integers(cup["fixture_indexes"])
        var unplayed = false
        for i in indexes { if try work.fixture(i)["home_goals"] == .null { unplayed = true } }
        if !unplayed { return }
        let value = try date(work,name,S.integer(cup["current_round"]))
        // Source rewrites even the played members of a mixed active round.
        for i in indexes { var fixture = try work.fixture(i);fixture["date"] = .string(value);try work.putFixture(i,fixture) }
    }
    private static func schedule(_ work: inout S, _ name: String, _ round: Int64, _ participants: [Int64], _ byes: [Int64]) throws {
        guard let rounds = dates[name],participants.count%2 == 0,let original = work.state["fixtures"]?.array else { throw Failure.malformedWorld }
        var fixtures = original,indexes:[Int64] = []
        let final = round == rounds.count && participants.count == 2 && byes.isEmpty
        for i in stride(from:0,to:participants.count,by:2) {
            indexes.append(Int64(fixtures.count));fixtures.append(.object(["competition":.string(name),"round":.integer(round),"date":.string(try date(work,name,round)),"home_club_key":.integer(participants[i]),"away_club_key":.integer(participants[i+1]),"home_goals":.null,"away_goals":.null,"winner_club_key":.null,"knockout":.bool(true),"is_final":.bool(final)]))
        }
        work.state["fixtures"] = .array(fixtures)
        var cup = try work.cup(name),history = try S.object(cup["rounds"] ?? .array([]));history[String(round)] = S.array(indexes)
        cup["current_round"] = .integer(round);cup["fixture_indexes"] = S.array(indexes);cup["byes"] = S.array(byes);cup["rounds"] = .object(history);try work.putCup(name,cup)
    }
    private static func date(_ work: S, _ name: String, _ round: Int64) throws -> String {
        guard let list = dates[name],round>0,round<=list.count else { throw Failure.malformedWorld }
        let md = list[Int(round)-1],season = try S.integer(work.state["calendar"]?["season"],fallback:1)
        let offset:Int64 = Int(md.prefix(2))!<7 ? 2026 : 2025
        let (year,overflow) = offset.addingReportingOverflow(season);guard !overflow else { throw Failure.malformedWorld }
        return "\(year)-\(md)"
    }
}
