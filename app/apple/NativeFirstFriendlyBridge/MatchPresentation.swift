import Foundation
import CoreFoundation

struct NativeMatchSummary {
    let effect: MatchEffect
    let timeline: [[String:Any]]
    let object: [String:Any]
    init(envelope: Data, intent: MatchIntent, receipt: MatchReceipt) throws {
        guard envelope.count <= 524288, receipt.completed, let expectedEffect = receipt.effect,
              let data = try MatchJSON.parse(envelope)["data"] as? [String:Any] else { throw CareerMatchFailure.invalidReport }
        try MatchJSON.keys(data,["schema_version","representation","account_id","career_id","operation_id","intent_sha256","expected_version","result_version","effect","timeline"],exact:true)
        guard try MatchJSON.integer(data["schema_version"]) == 1, data["representation"] as? String == "compact",
              try MatchJSON.integer(data["account_id"]) == intent.scope.accountID,
              try MatchJSON.integer(data["career_id"]) == intent.careerID,
              data["operation_id"] as? String == intent.operationID, data["intent_sha256"] as? String == intent.digest,
              try MatchJSON.integer(data["expected_version"]) == intent.expectedVersion,
              try MatchJSON.integer(data["result_version"]) == intent.expectedVersion + 1,
              let rawEffect = data["effect"] as? [String:Any], let actions = data["timeline"] as? [[String:Any]], actions.count <= 1000 else { throw CareerMatchFailure.invalidReport }
        effect = try MatchEffect(object: rawEffect)
        guard effect == expectedEffect else { throw CareerMatchFailure.invalidReport }
        var ids: [String] = []
        for action in actions {
            try MatchJSON.keys(action,["action_id","minute","commentary"],exact:true)
            guard let id = action["action_id"] as? String,
                  let text = action["commentary"] as? String, !text.isEmpty, text.utf8.count <= 4096 else { throw CareerMatchFailure.invalidReport }
            _ = try MatchJSON.integer(action["minute"],max:180); ids.append(id)
        }
        try effect.validateActionIDs(ids); timeline = actions
        object = ["fixture_index":effect.fixtureIndex,"fixture_date":effect.fixtureDate,"competition":effect.competition,
            "competition_round":effect.competitionRound,"home_club":effect.homeClub,"away_club":effect.awayClub,
            "home_goals":effect.homeGoals,"away_goals":effect.awayGoals,"penalties":rawEffect["penalties"]!,"timeline":actions]
    }
}

// Transient actual POST response only; never persisted or reconstructed from a receipt.
struct NativeOriginalMatch {
    let intent: MatchIntent
    let report: [String:Any]
    init(envelope: Data, intent: MatchIntent) throws {
        guard envelope.count <= 8 * 1024 * 1024,
              let data = try MatchJSON.parse(envelope)["data"] as? [String:Any],
              let report = data["match"] as? [String:Any],
              report["engine_version"] as? String == "spatial_v1",
              let body = try JSONSerialization.jsonObject(with: intent.submissionJSON) as? [String:Any],
              report["playback_mode"] as? String == body["playback_mode"] as? String,
              let lineups = report["lineups"] as? [String:Any],
              let identities = report["frame_player_identities"] as? [[String:Any]], identities.count >= 22, identities.count <= 64,
              let frames = report["frames"] as? [[String:Any]], !frames.isEmpty, frames.count <= 10000,
              let timeline = report["timeline"] as? [[String:Any]], timeline.count <= 1000,
              let ratings = report["ratings"] as? [[String:Any]], !ratings.isEmpty, ratings.count <= 64,
              let man = report["man_of_the_match"] as? [String:Any] else { throw CareerMatchFailure.invalidReport }
        for side in ["home","away"] {
            guard let eleven = lineups[side] as? [[String:Any]], eleven.count == 11 else { throw CareerMatchFailure.invalidReport }
            for player in eleven { _ = try MatchEffect.text(player["name"]) }
        }
        guard ["diagnostics","goals","assists","cards","injuries","substitutions","assistant_decisions","_frame_player_identities"].allSatisfy({report[$0] == nil}) else { throw CareerMatchFailure.invalidReport }
        for player in identities {
            _ = try MatchEffect.text(player["player_name"])
            _ = try MatchJSON.choice(player["side"],["home","away"])
        }
        for player in ratings + [man] {
            _ = try MatchEffect.text(player["player_name"]); _ = try MatchJSON.integer(player["rating_tenths"],max:100)
        }
        var previousTick = -1
        for frame in frames {
            let tick = try MatchJSON.integer(frame["tick"]); guard tick >= previousTick else { throw CareerMatchFailure.invalidReport }; previousTick = tick
            guard let ball = frame["ball"] as? [String:Any], let packed = frame["players_packed"] as? NSNumber,
                  CFGetTypeID(packed) == CFBooleanGetTypeID(), packed.boolValue,
                  let players = frame["players"] as? [Any], !players.isEmpty, players.count <= 110, players.count.isMultiple(of:5) else { throw CareerMatchFailure.invalidReport }
            for axis in ["x","y"] { try Self.coordinate(ball[axis]) }
            var frameIDs = Set<Int>()
            for i in stride(from:0,to:players.count,by:5) {
                let identity = try MatchJSON.integer(players[i],max:identities.count - 1)
                guard frameIDs.insert(identity).inserted else { throw CareerMatchFailure.invalidReport }
                try Self.coordinate(players[i+1]); try Self.coordinate(players[i+2])
            }
        }
        self.intent = intent; self.report = report
    }
    private static func coordinate(_ value: Any?) throws {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),n.doubleValue.isFinite,
              n.doubleValue >= 0,n.doubleValue <= 100 else { throw CareerMatchFailure.invalidReport }
    }
    func validated(against summary: NativeMatchSummary) throws -> [String:Any] {
        let e = summary.effect
        guard try MatchJSON.integer(report["fixture_index"],min:-4) == intent.fixtureIndex,
              e.fixtureIndex == intent.fixtureIndex,MatchIntent.supportedFriendlyRound(intent.fixtureIndex) == e.competitionRound,
              report["fixture_date"] as? String == e.fixtureDate, report["competition"] as? String == e.competition,
              try MatchJSON.integer(report["competition_round"]) == e.competitionRound,
              report["home_club"] as? String == e.homeClub, report["away_club"] as? String == e.awayClub,
              try MatchJSON.integer(report["home_goals"]) == e.homeGoals, try MatchJSON.integer(report["away_goals"]) == e.awayGoals,
              try MatchJSON.integer(report["final_seed"]) == e.finalSeed,
              let timeline = report["timeline"] as? [[String:Any]] else { throw CareerMatchFailure.invalidReport }
        let penaltyData = try JSONSerialization.data(withJSONObject: [report["penalties"] as Any? ?? NSNull()],options:[.sortedKeys])
        let expectedPenalty = try JSONSerialization.data(withJSONObject:[summary.object["penalties"]!],options:[.sortedKeys])
        guard penaltyData == expectedPenalty else { throw CareerMatchFailure.invalidReport }
        var last = -1
        for action in timeline {
            guard let id = action["action_id"] as? String,
                  let index = summary.timeline.firstIndex(where:{$0["action_id"] as? String == id}), index > last,
                  action["commentary"] as? String == summary.timeline[index]["commentary"] as? String,
                  try MatchJSON.integer(action["minute"],max:180) == MatchJSON.integer(summary.timeline[index]["minute"],max:180) else { throw CareerMatchFailure.invalidReport }
            last = index
        }
        if report["playback_mode"] as? String == "full", timeline.count != summary.timeline.count { throw CareerMatchFailure.invalidReport }
        return report
    }
}
