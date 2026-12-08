import Foundation

/// Source SeasonEngine selection, including AI-only emergency academy players.
public enum LocalSeasonSelection {
    public enum Failure: Error, Equatable { case malformedWorld, insufficientHumanSquad }
    public static func selection(world: inout LocalWorldState, clubKey: Int) throws -> LocalJSONValue {
        guard var state = world.state.object, let rawPlayers = state["players"]?.array,
              let clubs = state["clubs"]?.array, clubs.indices.contains(clubKey),
              let club = clubs[clubKey].object, let human = state["human_club_key"]?.integer else { throw Failure.malformedWorld }
        var players = try rawPlayers.map { value -> [String:LocalJSONValue] in
            guard let player = value.object, player["player_key"]?.integer != nil, player["club_key"]?.integer != nil else { throw Failure.malformedWorld }; return player
        }
        let called = Set(try LocalLineupValidator.calledUpPlayers(world:world))
        var squad = players.filter { p in p.matchInt("club_key") == clubKey && p.matchBool("registered",default:true) && p.matchString("squad_status",default:"main") != "reserve" && p.matchInt("injury_matches") == 0 && p.matchInt("suspension_matches") == 0 && !called.contains(p.matchInt("player_key")) }
        let formation = club.matchString("default_formation",default:"4-4-2-standard")
        if squad.count < 11 {
            guard Int64(clubKey) != human else { throw Failure.insufficientHumanSquad }
            for role in missingRoles(squad,formation:formation) {
                let player = try emergencyPlayer(world:world,players:players,club:club,clubKey:clubKey,position:role)
                players.append(player); squad.append(player)
            }
        }
        var available = squad, starting: [Int] = []
        for role in LocalMatchRules.roles(for:formation) {
            var candidates = available
            if role != "Goalkeeper" {
                let outfield = available.filter { $0.matchString("position") != "Goalkeeper" }
                if !outfield.isEmpty { candidates = outfield }
            }
            candidates.sort { left,right in
                let l = suitability(left,role:role,formation:formation), r = suitability(right,role:role,formation:formation)
                if l != r { return l > r }
                if left.matchInt("ability") != right.matchInt("ability") { return left.matchInt("ability") > right.matchInt("ability") }
                return left.matchInt("player_key") < right.matchInt("player_key")
            }
            guard let first = candidates.first else { throw Failure.malformedWorld }
            let key = first.matchInt("player_key"); starting.append(key); available.removeAll { $0.matchInt("player_key") == key }
        }
        let starters = Set(starting), bench = squad.map { $0.matchInt("player_key") }.filter { !starters.contains($0) }.prefix(5)
        let supplied = (club["default_tactics"]?.object ?? [:]).compactMapValues(\.string)
        let tactics = LocalTeamTactics.normalize(supplied)
        state["players"] = .array(players.map(LocalJSONValue.object))
        world = try LocalWorldState(state:.object(state))
        return .object(["starting":.array(starting.map { .integer(Int64($0)) }),"bench":.array(bench.map { .integer(Int64($0)) }),"formation":.string(formation),"mentality":.string(LocalTeamTactics.mentality(tactics)),"tactics":.object(tactics.mapValues(LocalJSONValue.string)),"individual_tactics":.array([])])
    }
    private static func suitability(_ player: [String:LocalJSONValue], role: String, formation: String) -> Int {
        LocalMatchRules.suitability(natural:player.matchString("position"),assigned:role,formation:formation,playerKey:player.matchInt("player_key"),skill:player.matchString("skill")).percent
    }
    private struct Assignment { let score: Int; let mask: Int }
    private static func missingRoles(_ squad: [[String:LocalJSONValue]], formation: String) -> [String] {
        let roles = LocalMatchRules.roles(for:formation)
        var order = [0], selections = [0:Assignment(score:0,mask:0)]
        for player in squad {
            var next = selections, nextOrder = order
            for key in order {
                let chosen = selections[key]!
                for (index,role) in roles.enumerated() {
                    let bit = 1 << index
                    if chosen.mask & bit != 0 { continue }
                    let score = chosen.score+suitability(player,role:role,formation:formation)*1000+player.matchInt("ability"), mask = chosen.mask|bit
                    if next[mask] == nil || score > next[mask]!.score {
                        if next[mask] == nil { nextOrder.append(mask) }
                        next[mask] = Assignment(score:score,mask:mask)
                    }
                }
            }
            selections = next; order = nextOrder
        }
        var best: Assignment?
        for key in order {
            let row = selections[key]!
            if row.mask.nonzeroBitCount != squad.count || (best != nil && row.score <= best!.score) { continue }
            best = row
        }
        let mask = best?.mask ?? 0
        return roles.enumerated().filter { mask & (1 << $0.offset) == 0 }.map(\.element)
    }
    private static func emergencyPlayer(world: LocalWorldState, players: [[String:LocalJSONValue]], club: [String:LocalJSONValue], clubKey: Int, position: String) throws -> [String:LocalJSONValue] {
        let key = (players.map { $0.matchInt("player_key") }.max().map { $0+1 }) ?? 1
        let seed = (key*37+clubKey*11)&255
        let established = players.filter { $0.matchInt("club_key") == clubKey && $0.matchString("development_profile") != "emergency-player" }
        let average = established.isEmpty ? club.matchInt("strength",default:128) : established.reduce(0) { $0+$1.matchInt("ability") }/established.count
        let potential = max(1,min(255,average-seed%4)), peak = position == "Goalkeeper" ? 28 : 26
        let ability = potential*(16-min(15,max(0,(peak-18)/2)))/16
        var player: [String:LocalJSONValue] = [
            "player_key":.integer(Int64(key)),"club_key":.integer(Int64(clubKey)),"source_player_id":.integer(Int64(-key)),
            "name":.string(club.matchString("name",default:"AI Club")+" Academy \(key)"),"source_name":.string("Academy \(key)"),"country":.string(club.matchString("country",default:"England")),
            "position":.string(position),"proficiency":.string("Natural"),"preferred_foot":.string(["Left back","Left midfield","Left wing"].contains(position) ? "Left" : "Right"),
            "age":.integer(18),"ability":.integer(Int64(ability)),"maximum_ability":.integer(Int64(potential)),"potential":.integer(Int64(potential)),"peak_age":.integer(Int64(peak)),
            "development_profile":.string("emergency-player"),"database_code":.integer(Int64(seed)),"skill_tier":.integer(0),"skill_variant":.integer(Int64(seed&15)),"legacy_profile_selector":.integer(Int64((seed&15)+1)),"development_code":.integer(0),"inferred_ability":.bool(true),
            "skill":.string(LocalWorldPlayers.skill(ability)),"fitness":.integer(220),"form":.integer(128),"confidence":.integer(128),"registered":.bool(true),"assessment_seed":.integer(Int64(seed)),
            "contract":.object(["expires_tick":.integer(Int64(try LocalContractClock.expiryAfterYears(world,years:5))),"weekly_wage_minor_units":.integer(Int64(LocalWorldPlayers.wage(ability,18,LocalWorldPlayers.skill(ability)))),"promised_role":.string("Squad player"),"renewal_cooldown_until_tick":.null]),"listed":.bool(false),"last_transfer_tick":.null]
        let attributes = LocalMatchSkills.attributes(player)
        player["attributes"] = .string("1:"+Data(LocalWorldPlayers.attributes.map { UInt8(attributes[$0]!) }).base64EncodedString())
        return player
    }
}
