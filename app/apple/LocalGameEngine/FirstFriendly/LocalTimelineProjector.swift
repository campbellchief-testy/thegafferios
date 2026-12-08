import Foundation

public enum LocalPlaybackMode: String, CaseIterable { case full, keyActions = "key-actions", criticalOnly = "critical-only", instant }
public enum LocalTimelineProjector {
    public static func forMode(_ timeline: [LocalJSONValue], mode: LocalPlaybackMode) -> [LocalJSONValue] {
        let projected: [LocalJSONValue]
        switch mode { case .full:projected = timeline; case .keyActions:projected = timeline.filter{["promising","major","critical"].contains($0["importance"]?.string ?? "")}; case .criticalOnly:projected = timeline.filter{$0["importance"] == .string("critical")}; case .instant:projected = [] }
        return mode != .instant && projected.isEmpty && !timeline.isEmpty ? [timeline.last!] : projected
    }
    // PHP lcfirst changes the initial ASCII byte; all source chance labels are ASCII.
    private static func lowerFirst(_ value: String) -> String { guard let byte = value.utf8.first, (65...90).contains(byte) else { return value }; return String(UnicodeScalar(byte+32))+value.dropFirst() }
    public static func commentary(_ action: LocalJSONValue) -> String {
        let a = action.object!, player = a.matchString("player_name"), club = a.matchString("club_name"), outcome = a.matchString("outcome")
        let penalty = a["chance_type"] == .string("penalty"), pattern = a["chance_type_label"]?.string
        let description = penalty ? " from the penalty spot" : (pattern?.isEmpty == false ? " after "+lowerFirst(pattern!) : "")
        switch outcome {
        case "goal":
            if penalty { return "\(player) scores from the spot for \(club)!" }
            let pattern = a["chance_type_label"]?.string ?? a["goal_type_label"]?.string
            return pattern?.isEmpty == false ? "\(player) scores for \(club) after \(lowerFirst(pattern!))!" : "\(player) scores for \(club)!"
        case "own-goal":return "Own goal by \(player)!"
        case "save":return "\(player) forces a fine save\(description)."
        case "post":return "\(player) hits the post\(description)."
        case "crossbar":return "\(player) hits the bar\(description)."
        case "blocked":return "\(player)'s effort is blocked\(description)."
        case "deflected":return "\(player)'s effort is deflected\(description)."
        case "over":return "\(player) sends the effort over the bar\(description)."
        case "wide":return "\(player) sends the effort just wide\(description)."
        case "yellow-card":return "\(player) goes into the book."
        case "red-card":return a["card_reason"] == .string("second-yellow") ? "\(player) receives a second yellow and is sent off." : "\(player) is shown a straight red card."
        case "injury":return "\(player) needs treatment."
        case "substitution":return "\(club) make a substitution."
        case "offside":return "\(club) are caught offside."
        case "foul":return "Free kick to \(club)."
        case "free-kick":return "\(player) stands over the free kick for \(club)."
        case "corner":return "Corner to \(club)."
        case "stoppage":return "The referee brings this passage to a close."
        case "extra-time-start":return "The scores are level. Extra time begins."
        case "penalty-kick-scored":return "\(player) scores. The shootout is \(a.matchInt("penalties_home"))–\(a.matchInt("penalties_away"))."
        case "penalty-kick-missed":
            let descriptions = ["saved":"sees the penalty saved","post":"hits the post and the ball rebounds away","crossbar":"strikes the crossbar","over":"sends the penalty over the bar","wide":"puts the penalty narrowly wide"]
            return "\(player) \(descriptions[a.matchString("penalty_miss_type")] ?? "misses"). The shootout remains \(a.matchInt("penalties_home"))–\(a.matchInt("penalties_away"))."
        case "penalty-shootout":return "\(club) win the penalty shootout \(a.matchInt("penalties_home"))–\(a.matchInt("penalties_away"))."
        case "tactical-change":return "\(club) change their approach."
        default:return "\(club) build through \(a.matchString("zone"))."
        }
    }
}
