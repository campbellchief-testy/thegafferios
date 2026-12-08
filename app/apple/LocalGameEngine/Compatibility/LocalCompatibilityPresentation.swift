import Foundation
import CryptoKit

internal extension LocalCompatibilitySimulation {
    func statistics() -> LocalJSONValue {
        let total = possessionTime["home"]!+possessionTime["away"]!
        let home = total == 0 ? 50 : LocalPHPNumber.round(Double(possessionTime["home"]!)*100/Double(total))
        var values: [String:[String:Int]] = [:]
        for side in ["home","away"] {
            values[side] = ["possession":side == "home" ? home : 100-home,"possession_sequences":sequences[side]!,"shots":0,"shots_on_target":0,"shots_off_target":0,"blocked_shots":0,"hit_woodwork":0,"saves":0,"corners":0,"offsides":0,"fouls":0,"yellow_cards":0,"red_cards":0]
        }
        for action in timeline {
            let side = action.matchString("side") == "home" ? "home" : "away", other = opponent(side), outcome = action.matchString("outcome")
            if LocalAttemptOutcome(rawValue:outcome) != nil {
                values[side]!["shots"]! += 1
                if ["goal","own-goal","save"].contains(outcome) { values[side]!["shots_on_target"]! += 1 }
                else if ["over","wide","post","crossbar"].contains(outcome) { values[side]!["shots_off_target"]! += 1 }
                else { values[side]!["blocked_shots"]! += 1 }
                if ["post","crossbar"].contains(outcome) { values[side]!["hit_woodwork"]! += 1 }
                if outcome == "save" { values[other]!["saves"]! += 1 }
            }
            if outcome == "corner" { values[side]!["corners"]! += 1 }
            if outcome == "offside" { values[side]!["offsides"]! += 1 }
            if ["foul","yellow-card","red-card"].contains(outcome) { values[side]!["fouls"]! += 1 }
            if outcome == "yellow-card" || action.matchString("card_reason") == "second-yellow" { values[side]!["yellow_cards"]! += 1 }
            if outcome == "red-card" { values[side]!["red_cards"]! += 1 }
        }
        return .object(values.mapValues { .object($0.mapValues(n)) })
    }
    func frames() -> [LocalJSONValue] {
        timeline.map { action in
            let positions = action["player_positions"]!.array!, active = positions.first { $0["active"] == .bool(true) }
            let outcome = action.matchString("outcome")
            return .object(["tick":action["simulation_tick"]!,"match_second":n(action.matchInt("minute")*60),"phase":action["phase"]!,"ball":.object(["x":action["ball_to"]!["x"]!,"y":action["ball_to"]!["y"]!,"z":n(["cross","clearance","goal","save"].contains(outcome) ? 1 : 0),"state":.string(action["restart"] == .null ? "in-flight" : "dead"),"controlling_player_key":active?["player_key"] ?? .null]),"players":.array(positions.map { position in
                .object(["player_key":position["player_key"]!,"x":position["x"]!,"y":position["y"]!,"facing":n(position["side"]?.string == "home" ? 0 : 180),"state":position["state"]!,"energy":position["energy"]!,"assigned_role":position["assigned_role"]!])
            })])
        }
    }
    func result(extraTime: Bool, penalties: LocalJSONValue) throws -> LocalJSONValue {
        let goals = timeline.filter { ["goal","own-goal"].contains($0.matchString("outcome")) }
        guard goals.filter({ $0.matchString("side") == "home" }).count == scores["home"], goals.filter({ $0.matchString("side") == "away" }).count == scores["away"] else { throw Failure.divergentScore }
        let cards = timeline.filter { ["yellow-card","red-card"].contains($0.matchString("outcome")) }, injuries = timeline.filter { $0.matchString("outcome") == "injury" }, substitutions = timeline.filter { $0.matchString("outcome") == "substitution" }
        let shock = (strengths["away"]!.rawTotal > strengths["home"]!.rawTotal+12 && scores["home"]! > scores["away"]!) || (strengths["home"]!.rawTotal > strengths["away"]!.rawTotal+12 && scores["away"]! > scores["home"]!)
        let assists: [LocalMatchAction] = goals.compactMap { goal in
            guard let key = goal["assist_player_key"], key != .null else { return nil }
            return ["player_key":key,"player_name":goal["assist_player_name"]!,"minute":goal["minute"]!]
        }
        var seen = Set<Int>()
        let participants = (selections["home"]!.starting+selections["away"]!.starting+onPitch["home"]!+onPitch["away"]!).filter { seen.insert($0).inserted }
        var ratings: [LocalMatchAction] = []
        for key in participants {
            let involvement = timeline.filter { $0.matchInt("player_key") == key }.count, club = players[key]!.matchInt("club_key"), home = club == homeClubKey
            let own = scores[home ? "home" : "away"]!, against = scores[home ? "away" : "home"]!
            let defensive = ["Goalkeeper","Left back","Right back","Centre back"].contains(players[key]!.matchString("position"))
            let goalsByPlayer = goals.filter { $0.matchInt("player_key") == key }.count, assistsByPlayer = assists.filter { $0.matchInt("player_key") == key }.count
            let yellow = cards.filter { $0.matchInt("player_key") == key && $0.matchString("outcome") == "yellow-card" }.count, red = cards.filter { $0.matchInt("player_key") == key && $0.matchString("outcome") == "red-card" }.count
            let outcome = own == against ? 0 : own > against ? 1 : -1
            let rating = max(10,min(100,65+min(15,involvement*2)+goalsByPlayer*10+assistsByPlayer*6+(outcome == 1 ? 2 : outcome == 0 ? 0 : -2)-(defensive ? min(8,against*2) : 0)+(defensive && against == 0 ? 5 : 0)-yellow*2-red*10))
            ratings.append(["player_key":n(key),"player_name":players[key]!["name"]!,"club_name":clubs[club]["name"]!,"rating_tenths":n(rating)])
        }
        ratings.sort { l,r in l.matchInt("rating_tenths") == r.matchInt("rating_tenths") ? l.matchInt("player_key") < r.matchInt("player_key") : l.matchInt("rating_tenths") > r.matchInt("rating_tenths") }
        let isKnockout = knockout || twoLegContext != nil
        func hash(_ suffix: String) -> LocalJSONValue { .string(SHA256.hash(data:Data("\(rng.state):\(suffix)".utf8)).map { String(format:"%02x",$0) }.joined()) }
        return .object(["ruleset":world.state["match_ruleset"] ?? .string("legacy_reconstructed_v1"),"result_source":.string("engine_final_state"),"home_club":clubs[homeClubKey]["name"]!,"away_club":clubs[awayClubKey]["name"]!,"home_goals":n(scores["home"]!),"away_goals":n(scores["away"]!),"extra_time":.bool(extraTime),"resolution":.object(["mode":.string(isKnockout ? "knockout" : "draw_allowed"),"extra_time_on_draw":.bool(isKnockout),"penalties_after_extra_time":.bool(isKnockout),"extra_time_played":.bool(extraTime),"decided_by_penalties":.bool(penalties != .null)]),"shock_result":.bool(shock),"penalties":penalties,"timeline":.array(timeline.map(LocalJSONValue.object)),"statistics":statistics(),"goals":.array(goals.map(LocalJSONValue.object)),"assists":.array(assists.map(LocalJSONValue.object)),"cards":.array(cards.map(LocalJSONValue.object)),"injuries":.array(injuries.map(LocalJSONValue.object)),"substitutions":.array(substitutions.map(LocalJSONValue.object)),"assistant_decisions":.array(timeline.filter { $0["assistant_decision"] == .bool(true) }.map(LocalJSONValue.object)),"ratings":.array(ratings.map(LocalJSONValue.object)),"man_of_the_match":.object(ratings[0]),"final_seed":n(Int(rng.state)),"team_colours":LocalClubColours.forMatch(homeSource:clubs[homeClubKey].matchString("source_name"),awaySource:clubs[awayClubKey].matchString("source_name")),"frames":.array(frames()),"decision_boundaries":.array([.object(["phase":n(3),"minute":n(45)]),.object(["phase":n(4),"minute":n(60)]),.object(["phase":n(5),"minute":n(75)])]),"resume_tokens":.object(["half-time":hash("3"),"sixty-minutes":hash("4"),"seventy-five-minutes":hash("5")]),"diagnostics":.object(["home":strengths["home"]!.jsonValue,"away":strengths["away"]!.jsonValue])])
    }
}
