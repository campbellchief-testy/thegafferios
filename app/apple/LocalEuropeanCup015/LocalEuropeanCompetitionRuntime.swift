import Foundation

/// Explicit PHP map traversal order, separate from canonical world hashes and persistence schema.
public struct LocalEuropeanCompetitionState: Equatable {
    public let world: LocalWorldState
    public let competitionOrder: [String]
    public init(world: LocalWorldState, competitionOrder: [String]) throws {
        let value = world.state["european_competitions"]
        let names: Set<String>
        if value == nil || value == .null || value == .array([]) { names = [] }
        else if let map = value?.object { names = Set(map.keys) }
        else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }
        guard competitionOrder.count == Set(competitionOrder).count,Set(competitionOrder) == names else { throw LocalEuropeanCompetitionRuntime.Failure.invalidCompetitionOrder }
        self.world = world; self.competitionOrder = competitionOrder
    }
}
public struct LocalEuropeanTieState: Equatable {
    public let aggregateHome: Int, aggregateAway: Int, awayGoalsHome: Int, awayGoalsAway: Int
    public let levelOnAggregate: Bool, levelOnAwayGoals: Bool, needsDecider: Bool
    public var value: LocalJSONValue { .object(["aggregate_home":.integer(Int64(aggregateHome)),"aggregate_away":.integer(Int64(aggregateAway)),"away_goals_home":.integer(Int64(awayGoalsHome)),"away_goals_away":.integer(Int64(awayGoalsAway)),"level_on_aggregate":.bool(levelOnAggregate),"level_on_away_goals":.bool(levelOnAwayGoals),"needs_decider":.bool(needsDecider)]) }
}

/// Pure scheduler surface. It does not simulate results or advance the local career's clock.
public enum LocalEuropeanCompetitionRuntime {
    public enum Failure: Error { case malformedWorld, invalidCompetitionOrder, unsupportedRound, insufficientQualifiedField }
    public static let europeanCup = "European Cup", cupWinnersCup = "Cup Winners' Cup", uefaCup = "UEFA Cup"
    private static let names = [europeanCup,cupWinnersCup,uefaCup]
    private typealias S = LocalEuropeanCompetitionSupport
    private typealias V = LocalJSONValue
    public static func initialize(state input: LocalEuropeanCompetitionState) throws -> LocalEuropeanCompetitionState {
        var work = try S(input); try initialize(&work); return try work.result()
    }
    public static func advanceCompletedStages(state input: LocalEuropeanCompetitionState) throws -> LocalEuropeanCompetitionState {
        var work = try S(input); try initialize(&work)
        for name in work.competitionOrder {
            let state = try work.competition(name), indexes = try S.integers(state["fixture_indexes"])
            if (state["winner"] != nil && state["winner"] != .null) || indexes.isEmpty { continue }
            let fixtures = try indexes.map{try work.fixture($0)}
            if fixtures.contains(where:{$0["home_goals"] == .null}) { continue }
            let stage = try S.text(state["stage"])
            if stage == "group-phase" { try completeGroups(&work,name:name); continue }
            if stage == "final" {
                var updated = state; updated["winner"] = S.n(try S.integer(fixtures[0]["winner_club_key"])); updated["fixture_indexes"] = .array([]); try work.put(name,updated); continue
            }
            let winners = try resolveTies(&work,name:name)
            var updated = try work.competition(name), completed = try S.list(updated["completed_stages"])
            completed.append(.object(["stage":state["stage"]!,"round":state["round"]!,"fixture_indexes":state["fixture_indexes"]!,"ties":updated["ties"]!]))
            updated["completed_stages"] = .array(completed); try work.put(name,updated)
            let round = try S.integer(state["round"])
            if name == europeanCup && round == 2 { try scheduleGroups(&work,clubs:winners) }
            else if name == cupWinnersCup && round == 4 { try neutralFinal(&work,name:name,clubs:winners,round:5,monthDay:"01-27") }
            else if name == uefaCup && round == 5 {
                guard let winner = winners.first else { throw Failure.malformedWorld }
                updated = try work.competition(name); updated["winner"] = S.n(winner); updated["fixture_indexes"] = .array([]); try work.put(name,updated)
            } else {
                let nextRound = try S.add(round,1)
                try scheduleRound(&work,name:name,participants:winners,round:nextRound)
                updated = try work.competition(name); updated["stage"] = .string("round-\(nextRound)"); updated["round"] = S.n(nextRound); try work.put(name,updated)
            }
        }
        return try work.result()
    }
    public static func qualificationFields(world: LocalWorldState, season: Int? = nil) throws -> [String:[Int]] {
        let work = try S(reading:world)
        let season = try season ?? S.integer(work.state["calendar"]?["season"],fallback:1)
        let euro = try work.orderedDivision("Euro Super League"), premier = try work.orderedDivision("Premier League")
        var used = Set<Int>(), fields: [String:[Int]] = [:]
        let states = work.state["european_competitions"] == nil || work.state["european_competitions"] == .null ? [:] : try S.object(work.state["european_competitions"])
        // Source holders are looked up by these fixed keys; iteration order cannot affect their unique keys.
        func holder(_ name: String) -> Int? { states[name]?["winner"]?.integer.flatMap(Int.init(exactly:)) }
        func domestic(_ preferred: V?) throws -> Int? { if preferred == nil || preferred == .null { return nil }; return try S.integer(preferred) }
        var field = S.takeUnique([holder(europeanCup)] + euro.prefix(4).map(Optional.some),used:&used)
        field += S.takeUnique([S.qualifier(premier.first,premier:premier,used:used)],used:&used); fields[europeanCup] = field
        field = S.takeUnique([holder(cupWinnersCup)] + euro.dropFirst(4).prefix(4).map(Optional.some),used:&used)
        field += S.takeUnique([S.qualifier(try domestic(work.state["cups"]?["FA Cup"]?["winner"]),premier:premier,used:used)],used:&used); fields[cupWinnersCup] = field
        field = S.takeUnique([holder(uefaCup)] + euro.dropFirst(8).prefix(8).map(Optional.some),used:&used)
        field += S.takeUnique([S.qualifier(premier.dropFirst().first,premier:premier,used:used)],used:&used)
        field += S.takeUnique([S.qualifier(try domestic(work.state["cups"]?["League Cup"]?["winner"]),premier:premier,used:used)],used:&used); fields[uefaCup] = field
        var pool: [Int] = []
        for club in try S.list(work.state["clubs"]) where club["division"] == .string("European non-league") {
            let key = try S.integer(club["club_key"]); if !used.contains(key) { pool.append(key) }
        }
        pool = try work.shuffled(pool,stream:"qualification-season-\(season)")
        for name in names {
            field = fields[name]!
            while field.count < 32 && !pool.isEmpty { let key = pool.removeFirst(); if used.insert(key).inserted { field.append(key) } }
            guard field.count == 32 else { throw Failure.insufficientQualifiedField }; fields[name] = field
        }
        return fields
    }
    public static func prepareNextSeason(state input: LocalEuropeanCompetitionState) throws -> LocalEuropeanCompetitionState {
        var work = try S(input); let season = try S.integer(work.state["calendar"]?["season"])
        work.state["next_european_entrants"] = .object(try qualificationFields(world:input.world,season:S.add(season,1)).mapValues(S.array))
        return try work.result()
    }
    public static func isEuropeanFixture(fixture: LocalJSONValue) -> Bool { names.contains(fixture["competition"]?.string ?? "") }
    public static func decidingLegContext(world: LocalWorldState, fixture: LocalJSONValue) throws -> LocalTwoLegContext? {
        guard fixture["leg"] == .integer(2),let tie = fixture["european_tie_key"],tie != .null else { return nil }
        let first = try S.list(world.state["fixtures"]).first{$0["european_tie_key"] == tie && $0["leg"] == .integer(1)}
        guard let first = first,let firstHome = first["home_goals"],firstHome != .null else { return nil }
        return LocalTwoLegContext(firstLegHome:try S.integer(first["home_goals"]),firstLegAway:try S.integer(first["away_goals"]))
    }
    public static func tieState(firstLeg: LocalTwoLegContext, secondLegHome: Int, secondLegAway: Int) throws -> LocalEuropeanTieState {
        let (home,hOverflow) = firstLeg.firstLegAway.addingReportingOverflow(secondLegHome), (away,aOverflow) = firstLeg.firstLegHome.addingReportingOverflow(secondLegAway)
        guard !hOverflow,!aOverflow else { throw Failure.malformedWorld }
        return LocalEuropeanTieState(aggregateHome:home,aggregateAway:away,awayGoalsHome:firstLeg.firstLegAway,awayGoalsAway:secondLegAway,levelOnAggregate:home == away,levelOnAwayGoals:firstLeg.firstLegAway == secondLegAway,needsDecider:firstLeg.needsDecider(home:secondLegHome,away:secondLegAway))
    }
    private static func initialize(_ work: inout S) throws {
        if let existing = work.state["european_competitions"],existing != .null {
            for name in work.competitionOrder { var state = try work.competition(name); state["reserved_dates"] = try work.reserved(name); try work.put(name,state); try repairDates(&work,name:name) }; return
        }
        let fields: [String:V]
        if let existing = work.state["next_european_entrants"],existing != .null { fields = try S.object(existing) }
        else { fields = try qualificationFields(world:work.world()).mapValues(S.array) }
        work.state["european_competitions"] = .object([:]); work.competitionOrder = names
        for name in names {
            guard let entrants = fields[name] else { throw Failure.malformedWorld }
            try work.put(name,["entrants":entrants,"holder":.null,"winner":.null,"stage":.string("round-1"),"round":S.n(1),"fixture_indexes":.array([]),"ties":.array([]),"groups":.array([]),"completed_stages":.array([]),"reserved_dates":try work.reserved(name)])
            try scheduleRound(&work,name:name,participants:S.integers(entrants),round:1)
        }
        work.state.removeValue(forKey:"next_european_entrants")
    }
    private static func repairDates(_ work: inout S, name: String) throws {
        let state = try work.competition(name)
        for index in try S.integers(state["fixture_indexes"] ?? .array([])) {
            var fixture = try work.fixture(index)
            if fixture["home_goals"] != nil && fixture["home_goals"] != .null { continue }
            let date: String
            if state["stage"] == .string("group-phase") {
                let day = max(1,try S.integer(fixture["group_matchday"],fallback:1)); guard S.groupDates.indices.contains(day-1) else { throw Failure.malformedWorld }; date = try work.seasonDate(S.groupDates[day-1])
            } else if state["stage"] == .string("final") && name != uefaCup { date = try work.seasonDate(name == europeanCup ? "03-13" : "01-27") }
            else {
                let dates = try work.roundDates(S.integer(fixture["round"],fallback:1)), leg = max(0,try S.subtract(S.integer(fixture["leg"],fallback:1),1))
                guard dates.indices.contains(leg) else { throw Failure.malformedWorld }; date = dates[leg]
            }
            fixture["date"] = .string(date); try work.putFixture(index,fixture)
        }
    }
    private static func scheduleRound(_ work: inout S, name: String, participants: [Int], round: Int) throws {
        let season = try S.integer(work.state["calendar"]?["season"],fallback:1), teams = try work.shuffled(participants,stream:"season-\(season)-\(name)-\(round)"), dates = try work.roundDates(round)
        guard teams.count%2 == 0 else { throw Failure.malformedWorld }
        var indexes: [Int] = [],ties: [V] = []
        for offset in stride(from:0,to:teams.count,by:2) {
            let a = teams[offset],b = teams[offset+1], key = name.replacingOccurrences(of:" ",with:"-").replacingOccurrences(of:"'",with:"").lowercased()+"-\(round)-\(offset/2)"
            var pair: [Int] = []
            for leg in 1...2 {
                pair.append(try work.append(["competition":.string(name),"round":S.n(round),"date":.string(dates[leg-1]),"home_club_key":S.n(leg == 1 ? a : b),"away_club_key":S.n(leg == 1 ? b : a),"home_goals":.null,"away_goals":.null,"winner_club_key":.null,"knockout":.bool(false),"is_final":.bool(name == uefaCup && round == 5 && leg == 2),"european_tie_key":.string(key),"leg":S.n(leg),"deciding_leg":.bool(leg == 2)]))
            }
            indexes += pair; ties.append(.object(["tie_key":.string(key),"team_a":S.n(a),"team_b":S.n(b),"first_leg_fixture_index":S.n(pair[0]),"second_leg_fixture_index":S.n(pair[1]),"winner_club_key":.null,"resolved_by":.null]))
        }
        var state = try work.competition(name); state["fixture_indexes"] = S.array(indexes); state["ties"] = .array(ties); try work.put(name,state)
    }
    private static func resolveTies(_ work: inout S, name: String) throws -> [Int] {
        var state = try work.competition(name),ties = try S.list(state["ties"]),winners: [Int] = []
        for i in ties.indices {
            var tie = try S.object(ties[i]); let first = try work.fixture(S.integer(tie["first_leg_fixture_index"])), secondIndex = try S.integer(tie["second_leg_fixture_index"]); var second = try work.fixture(secondIndex)
            let a = try S.integer(tie["team_a"]),b = try S.integer(tie["team_b"]), aggregateA = try S.add(S.integer(first["home_goals"]),S.integer(second["away_goals"])),aggregateB = try S.add(S.integer(first["away_goals"]),S.integer(second["home_goals"]))
            let winner: Int,resolved: String
            if aggregateA != aggregateB { winner = aggregateA > aggregateB ? a : b; resolved = "aggregate" }
            else if try S.integer(second["away_goals"]) != S.integer(first["away_goals"]) { winner = try S.integer(second["away_goals"]) > S.integer(first["away_goals"]) ? a : b; resolved = "away-goals" }
            else {
                if let key = second["winner_club_key"]?.integer { winner = Int(key) }
                else { guard let seed = work.state["base_seed"]?.integer else { throw Failure.malformedWorld }; var rng = SeededRandom.named(baseSeed:seed,stream:"european-shootout-"+(try S.text(tie["tie_key"]))); winner = try rng.between(0,1) == 0 ? a : b }
                resolved = "penalties"; second["penalty_winner_club_key"] = S.n(winner)
            }
            second["winner_club_key"] = S.n(winner); second["aggregate"] = .object(["team_a":S.n(aggregateA),"team_b":S.n(aggregateB)]); second["resolved_by"] = .string(resolved)
            tie["winner_club_key"] = S.n(winner); tie["resolved_by"] = .string(resolved); ties[i] = .object(tie); try work.putFixture(secondIndex,second); winners.append(winner)
        }
        state["ties"] = .array(ties); try work.put(name,state); return winners
    }
    private static func scheduleGroups(_ work: inout S, clubs: [Int]) throws {
        guard clubs.count >= 8 else { throw Failure.malformedWorld }
        let groups = [Array(clubs.prefix(4)),Array(clubs.dropFirst(4).prefix(4))],dates = try S.groupDates.map{try work.seasonDate($0)}
        var all: [Int] = [],states: [V] = []
        for (groupIndex,teams) in groups.enumerated() {
            var rotation = teams,indexes: [Int] = []
            for matchday in 0..<3 {
                for match in 0..<2 {
                    let home = rotation[match],away = rotation[3-match]
                    for dateIndex in [matchday,matchday+3] {
                        let reverse = dateIndex >= 3,index = try work.append(["competition":.string(europeanCup),"round":S.n(3),"date":.string(dates[dateIndex]),"home_club_key":S.n(reverse ? away : home),"away_club_key":S.n(reverse ? home : away),"home_goals":.null,"away_goals":.null,"knockout":.bool(false),"is_final":.bool(false),"european_group":S.n(groupIndex+1),"group_matchday":S.n(dateIndex+1)])
                        all.append(index); indexes.append(index)
                    }
                }
                rotation = [rotation[0],rotation[3],rotation[1],rotation[2]]
            }
            states.append(.object(["name":.string(groupIndex == 0 ? "A" : "B"),"clubs":S.array(teams),"fixture_indexes":S.array(indexes),"table":.array([])]))
        }
        var state = try work.competition(europeanCup);state["stage"] = .string("group-phase");state["round"] = S.n(3);state["fixture_indexes"] = S.array(all);state["groups"] = .array(states);state["ties"] = .array([]);try work.put(europeanCup,state)
    }
    private static func completeGroups(_ work: inout S, name: String) throws {
        var state = try work.competition(name),groups = try S.list(state["groups"]),winners: [Int] = []
        for i in groups.indices {
            var group = try S.object(groups[i]); let teams = try S.integers(group["clubs"]);var table: [Int:[String:V]] = [:]
            for key in teams { table[key] = S.groupRow() }
            for index in try S.integers(group["fixture_indexes"]) {
                let fixture = try work.fixture(index),home = try S.integer(fixture["home_club_key"]),away = try S.integer(fixture["away_club_key"]),homeGoals = try S.integer(fixture["home_goals"]),awayGoals = try S.integer(fixture["away_goals"])
                guard let homeRow = table[home],let awayRow = table[away] else { throw Failure.malformedWorld }
                table[home] = try S.groupResult(homeRow,goals:homeGoals,against:awayGoals);table[away] = try S.groupResult(awayRow,goals:awayGoals,against:homeGoals)
            }
            var scores: [Int:[Int]] = [:]
            for key in teams { let row = table[key]!;scores[key] = [try S.integer(row["points"]),try S.subtract(S.integer(row["goals_for"]),S.integer(row["goals_against"])),try S.integer(row["goals_for"])] }
            // PHP8 stable usort retains original group order for equal sporting keys, not club-key order.
            let ordered = teams.enumerated().sorted{a,b in scores[a.element] == scores[b.element] ? a.offset < b.offset : scores[b.element]!.lexicographicallyPrecedes(scores[a.element]!)}.map(\.element)
            group["table"] = .array(ordered.map{key in var row = table[key]!;row["club_key"] = S.n(key);return .object(row)})
            groups[i] = .object(group);guard let winner = ordered.first else { throw Failure.malformedWorld };winners.append(winner)
        }
        state["groups"] = .array(groups);var completed = try S.list(state["completed_stages"]);completed.append(.object(["stage":.string("group-phase"),"round":S.n(3),"fixture_indexes":state["fixture_indexes"]!,"groups":.array(groups)]));state["completed_stages"] = .array(completed);try work.put(name,state)
        try neutralFinal(&work,name:name,clubs:winners,round:4,monthDay:"03-13")
    }
    private static func neutralFinal(_ work: inout S, name: String, clubs: [Int], round: Int, monthDay: String) throws {
        guard clubs.count >= 2 else { throw Failure.malformedWorld }
        let index = try work.append(["competition":.string(name),"round":S.n(round),"date":.string(try work.seasonDate(monthDay)),"home_club_key":S.n(clubs[0]),"away_club_key":S.n(clubs[1]),"home_goals":.null,"away_goals":.null,"winner_club_key":.null,"knockout":.bool(true),"is_final":.bool(true),"neutral_venue":.bool(true)])
        var state = try work.competition(name);state["stage"] = .string("final");state["round"] = S.n(round);state["fixture_indexes"] = S.array([index]);try work.put(name,state)
    }
}
