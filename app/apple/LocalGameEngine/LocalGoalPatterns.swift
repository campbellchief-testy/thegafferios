import Foundation

public enum LocalGoalType: String, CaseIterable {
    case crossFromLeft = "cross-from-left", crossFromRight = "cross-from-right", runAndShot = "run-and-shot"
    case leftWingOverlap = "left-wing-overlap", rightWingOverlap = "right-wing-overlap", centralCombinationRun = "central-combination-run", centralCombinationShot = "central-combination-shot", longBall = "long-ball"
    case directFreeKickLeft = "direct-free-kick-left", directFreeKickCentre = "direct-free-kick-centre", directFreeKickRight = "direct-free-kick-right", penalty, interplay
    public var isDirectFreeKick: Bool { [.directFreeKickLeft,.directFreeKickCentre,.directFreeKickRight].contains(self) }
    public var label: String {
        switch self {
        case .crossFromLeft:return "Cross from the left"; case .crossFromRight:return "Cross from the right"; case .runAndShot:return "Run and shot"
        case .leftWingOverlap:return "Left-wing overlap"; case .rightWingOverlap:return "Right-wing overlap"
        case .centralCombinationRun:return "Central combination and run"; case .centralCombinationShot:return "Central combination and shot"
        case .longBall:return "Long ball into the area"; case .directFreeKickLeft:return "Direct free kick from the left"
        case .directFreeKickCentre:return "Direct free kick from the centre"; case .directFreeKickRight:return "Direct free kick from the right"
        case .penalty:return "Penalty"; case .interplay:return "Passing interplay"
        }
    }
}
public enum LocalGoalPatterns {
    public static func select(tactics: [String:String], roles: [String], rng: inout SeededRandom) throws -> LocalGoalType {
        let short = (tactics["passing"] ?? "short-passes") == "short-passes", quick = (tactics["possession"] ?? "keep-ball") == "pass-quickly", push = (tactics["positioning"] ?? "stay-back") == "push-forward"
        let left = roles.contains { ["Left back","Left midfield","Left wing"].contains($0) }, right = roles.contains { ["Right back","Right midfield","Right wing"].contains($0) }
        let weights = [left ? 6 : 2,right ? 6 : 2,7+(push ? 1 : 0),left ? 4+(push ? 3 : 0) : 0,right ? 4+(push ? 3 : 0) : 0,5+(short ? 3 : 0),6+(short ? 3 : 0),short ? 2 : 11,1,2,1,2,6+(short ? 4 : 0)+(quick ? 0 : 2)]
        var roll = Int(try rng.between(1,Int64(weights.reduce(0,+))))
        for (index,weight) in weights.enumerated() { roll -= weight; if roll <= 0 { return LocalGoalType.allCases[index] } }
        return .interplay
    }
    public static func assist(type: LocalGoalType, playerKeys: [Int], roles: [Int:String], scorer: Int, rng: inout SeededRandom) throws -> Int? {
        if type.isDirectFreeKick || [.runAndShot,.penalty].contains(type) { return nil }
        let preferred: [String]
        switch type {
        case .crossFromLeft,.leftWingOverlap:preferred = ["Left wing","Left midfield","Left back"]
        case .crossFromRight,.rightWingOverlap:preferred = ["Right wing","Right midfield","Right back"]
        case .longBall:preferred = ["Centre back","Left back","Right back","Goalkeeper"]
        default:preferred = ["Attacking midfield","Centre midfield","Defensive midfield","Centre forward"]
        }
        var candidates = playerKeys.filter { $0 != scorer && preferred.contains(roles[$0] ?? "") }
        if candidates.isEmpty { candidates = playerKeys.filter { $0 != scorer } }
        return candidates.isEmpty ? nil : candidates[Int(try rng.between(0,Int64(candidates.count-1)))]
    }
}
