import Foundation

/// The source public/private report split. The compact saved report has no replay frames.
public enum LocalMatchReportProjection {
    public enum Failure: Error { case malformedResult, stalePlayer }
    public struct Prepared {
        public let result: LocalJSONValue
        public let frames: [LocalJSONValue]
        public let identityKeys: [Int64]
    }
    public static func prepare(_ raw: LocalJSONValue) throws -> Prepared {
        guard var result = raw.object, let timeline = result["timeline"]?.array, let frames = result["frames"]?.array else { throw Failure.malformedResult }
        var order: [Int64] = [], identities: [String:LocalJSONValue] = [:]
        result["timeline"] = .array(try timeline.map { value in
            guard var a = value.object else { throw Failure.malformedResult }
            for position in a["player_positions"]?.array ?? [] {
                guard let key = position["player_key"]?.integer, let name = position["player_name"], let side = position["side"], let role = position["assigned_role"] else { throw Failure.malformedResult }
                if identities[String(key)] == nil { order.append(key) }; identities[String(key)] = .object(["player_name":name,"side":side,"assigned_role":role])
            }
            if !a.matchString("outcome").hasPrefix("penalty-kick-") { a.removeValue(forKey:"player_positions") }
            return .object(a)
        })
        result["_frame_player_identities"] = .object(identities); result.removeValue(forKey:"frames")
        return Prepared(result:.object(result),frames:frames,identityKeys:order)
    }
    public static func stored(_ result: LocalJSONValue, fixture: LocalJSONValue, fixtureIndex: Int) throws -> LocalJSONValue {
        guard var report = result.object, let timeline = report["timeline"]?.array else { throw Failure.malformedResult }
        report["timeline"] = .array(timeline.map { value in var a = value.object!; for key in ["player_positions","actor_position","ball_from","ball_to","frame_start","play_frame_start","frame_end","tactical_context"] { a.removeValue(forKey:key) }; return .object(a) })
        for key in ["frames","diagnostics","goals","assists","cards","injuries","substitutions","assistant_decisions"] { report.removeValue(forKey:key) }
        report["report_version"] = .integer(2); report["fixture_index"] = .integer(Int64(fixtureIndex)); report["competition"] = fixture["competition"]!; report["competition_round"] = fixture["round"]!; report["fixture_date"] = fixture["date"]!
        return .object(report)
    }
    public static func publicReport(_ prepared: Prepared, result: LocalJSONValue, mode: LocalPlaybackMode) throws -> LocalJSONValue {
        guard var report = result.object, let identities = report["_frame_player_identities"]?.object, let timeline = report["timeline"]?.array else { throw Failure.malformedResult }
        for key in ["_frame_player_identities","diagnostics","goals","assists","cards","injuries","substitutions","assistant_decisions"] { report.removeValue(forKey:key) }
        report["ratings"] = .array((report["ratings"]?.array ?? []).map { value in var r = value.object!; r.removeValue(forKey:"player_key"); return .object(r) })
        var mom = report["man_of_the_match"]!.object!; mom.removeValue(forKey:"player_key"); report["man_of_the_match"] = .object(mom)
        let projected = mode == .full ? timeline : LocalTimelineProjector.forMode(timeline,mode:mode == .instant ? .keyActions : mode)
        report["timeline"] = .array(projected.map { value in
            var a = value.object!; a["commentary"] = .string(LocalTimelineProjector.commentary(value))
            if let positions = a["player_positions"]?.array { a["player_positions"] = .array(positions.map { value in var p = value.object!; p.removeValue(forKey:"player_key"); return .object(p) }) }
            if !a.matchString("outcome").hasPrefix("penalty-kick-") { a.removeValue(forKey:"player_positions") }
            for key in ["player_key","primary_player_id","replaced_player_key","assist_player_key","secondary_player_key","opponent_player_key"] { a.removeValue(forKey:key) }
            return .object(a)
        })
        report["frame_player_identities"] = .array(prepared.identityKeys.map{identities[String($0)]!})
        let indexes = Dictionary(uniqueKeysWithValues:prepared.identityKeys.enumerated().map{($0.element,$0.offset)})
        report["frames"] = .array(try prepared.frames.map { value in
            guard var f = value.object, var ball = f["ball"]?.object else { throw Failure.malformedResult }
            if f["players_packed"] == .bool(true) {
                guard var players = f["players"]?.array, players.count%5 == 0 else { throw Failure.malformedResult }
                for index in stride(from:0,to:players.count,by:5) { guard let key = players[index].integer else { throw Failure.malformedResult }; players[index] = .integer(Int64(indexes[key] ?? -1)) }
                f["players"] = .array(players)
            }
            ball["controlling_player_key"] = .null; f["ball"] = .object(ball); return .object(f)
        })
        return .object(report)
    }
    public static func lineup(world: LocalWorldState, selection: LocalMatchSelection) throws -> LocalJSONValue {
        let players = Dictionary(uniqueKeysWithValues:world.state["players"]!.array!.map{($0["player_key"]!.integer!,$0.object!)}), roles = LocalMatchRules.roles(for:selection.formation)
        return .array(try selection.starting.enumerated().map { i,key in
            guard let p = players[Int64(key)] else { throw Failure.stalePlayer }
            let natural = p.matchString("position"), skill = p.matchString("skill")
            return .object(["name":p["name"]!,"position":.string(natural),"age":p["age"]!,"assigned_role":.string(roles[i]),"suitability":.string(LocalMatchRules.suitability(natural:natural,assigned:roles[i],formation:selection.formation,playerKey:key,skill:skill).label),"rating":.string(skill)])
        })
    }
}
