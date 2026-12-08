import Foundation

public enum LocalLineupValidator {
    public enum Failure: Error, Equatable {
        case malformedWorld, unsupportedFormation, startingCount, benchCount, duplicatePlayer
        case stalePlayer, wrongClub, notRegistered(String), reserveSquad(String), unavailable(String), internationalDuty(String), goalkeeperOutfield(String)
        public var message: String {
            switch self {
            case .malformedWorld:return "The local world is malformed."
            case .unsupportedFormation:return "Choose a supported formation."
            case .startingCount:return "Select exactly eleven starting players."
            case .benchCount:return "Select no more than five substitutes."
            case .duplicatePlayer:return "A player cannot appear more than once in the match squad."
            case .stalePlayer:return "The saved team selection is out of date. Re-select your team and try again."
            case .wrongClub:return "Every selected player must belong to the club."
            case .notRegistered(let name):return "\(name) is not registered to play."
            case .reserveSquad(let name):return "\(name) is in the reserve squad and cannot be selected."
            case .unavailable(let name):return "\(name) is unavailable for this match."
            case .internationalDuty(let name):return "\(name) is unavailable due to an international call-up."
            case .goalkeeperOutfield(let name):return "\(name) is a goalkeeper and can only play in the goalkeeper position."
            }
        }
    }
    public static func validate(world: LocalWorldState, clubKey: Int, starting: [Int], bench: [Int], formation: String) throws {
        guard LocalMatchRules.supportedFormations.contains(formation) else { throw Failure.unsupportedFormation }
        guard starting.count == 11 else { throw Failure.startingCount }
        guard bench.count <= 5 else { throw Failure.benchCount }
        guard Set(starting+bench).count == starting.count+bench.count else { throw Failure.duplicatePlayer }
        guard let values = world.state["players"]?.array else { throw Failure.malformedWorld }
        var players: [Int:[String:LocalJSONValue]] = [:]
        for value in values {
            guard let player = value.object, let key = player["player_key"]?.integer else { throw Failure.malformedWorld }
            players[Int(key)] = player
        }
        let callups = try calledUpPlayers(world:world)
        for key in starting+bench {
            guard let player = players[key] else { throw Failure.stalePlayer }
            guard player["club_key"]?.integer == Int64(clubKey) else { throw Failure.wrongClub }
            guard player.matchBool("registered") else { throw Failure.notRegistered(player.matchString("name")) }
            guard player.matchString("squad_status",default:"main") != "reserve" else { throw Failure.reserveSquad(player.matchString("name")) }
            guard player.matchInt("injury_matches") <= 0 && player.matchInt("suspension_matches") <= 0 else { throw Failure.unavailable(player.matchString("name")) }
            guard !callups.contains(key) else { throw Failure.internationalDuty(player.matchString("name")) }
        }
        if world.state["human_club_key"]?.integer == Int64(clubKey) {
            let roles = LocalMatchRules.roles(for:formation)
            for (index,key) in starting.enumerated() where players[key]!.matchString("position") == "Goalkeeper" && roles[index] != "Goalkeeper" { throw Failure.goalkeeperOutfield(players[key]!.matchString("name")) }
        }
    }
    public static func isInternationalWindow(_ fixture: [String:LocalJSONValue]) -> Bool {
        if ["FA Cup","League Cup"].contains(fixture.matchString("competition")) { return [5,6].contains(fixture.matchInt("round")) }
        return !fixture.matchBool("knockout") && [8,18,28].contains(fixture.matchInt("round"))
    }
    public static func calledUpPlayers(world: LocalWorldState) throws -> [Int] {
        guard let index = world.state["active_fixture_index"]?.integer else { return [] }
        guard let fixtures = world.state["fixtures"]?.array, index >= 0, index < fixtures.count, let fixture = fixtures[Int(index)].object, isInternationalWindow(fixture) else { return [] }
        guard let human = world.state["human_club_key"]?.integer,
              [fixture["home_club_key"]?.integer,fixture["away_club_key"]?.integer].contains(human) else { return [] }
        guard let clubs = world.state["clubs"]?.array, human >= 0, human < clubs.count, let values = world.state["players"]?.array,
              let seed = world.state["base_seed"]?.integer else { throw Failure.malformedWorld }
        let country = clubs[Int(human)]["country"]?.string ?? "England", season = world.state["calendar"]?["season"]?.integer ?? 1
        var rng = SeededRandom.named(baseSeed:seed,stream:"international-duty-limit-\(season)-\(index)-\(human)")
        let limit = Int(try rng.between(4,6))
        let selectable = values.compactMap(\.object).filter { $0["club_key"]?.integer == human && $0.matchBool("registered",default:true) && $0.matchInt("injury_matches") == 0 && $0.matchInt("suspension_matches") == 0 }
        var keepers = selectable.filter { $0.matchString("position") == "Goalkeeper" }.count
        var outfield = selectable.count-keepers
        func asciiFold(_ value: String) -> [UInt8] { value.utf8.map { (65...90).contains($0) ? $0+32 : $0 } }
        let eligible = selectable.filter { player in
            asciiFold(player.matchString("country",default:country)) != asciiFold(country) && ["Excellent","Superb","Supremo","Ace"].contains(player.matchString("skill"))
        }.sorted { l,r in l.matchInt("ability") == r.matchInt("ability") ? l.matchInt("player_key") < r.matchInt("player_key") : l.matchInt("ability") > r.matchInt("ability") }
        var result: [Int] = []
        for player in eligible {
            let goalkeeper = player.matchString("position") == "Goalkeeper"
            if (goalkeeper && keepers <= 1) || (!goalkeeper && outfield <= 10) { continue }
            result.append(player.matchInt("player_key"))
            if goalkeeper { keepers -= 1 } else { outfield -= 1 }
            if result.count >= limit { break }
        }
        return result
    }
}
