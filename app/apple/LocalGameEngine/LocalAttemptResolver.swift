import Foundation

public enum LocalAttemptOutcome: String, CaseIterable {
    case post, crossbar, saved = "save", blocked, deflected, goal, ownGoal = "own-goal", over, wide
}
public enum LocalAttemptResolver {
    public static func attackerWins(_ attacker: Int, _ defender: Int, rng: inout SeededRandom) throws -> Bool {
        let attack = max(1,attacker), defence = max(1,defender)
        let (total, overflow) = attack.addingReportingOverflow(defence)
        guard !overflow else { throw SeededRandom.RandomFailure.intervalOverflow }
        return try rng.between(0,Int64(total-1)) < attack
    }
    public static func resolve(attempt: Int, block: Int, accuracy: Int, goalkeeper: Int, rng: inout SeededRandom, valid: Bool = true, deflectionCanBecomeOwnGoal: Bool = false) throws -> LocalAttemptOutcome {
        if try !attackerWins(attempt,block,rng:&rng) {
            if try rng.between(0,4) == 0 {
                if deflectionCanBecomeOwnGoal {
                    if try rng.between(0,15) == 0 { return valid ? .ownGoal : .deflected }
                }
                return .deflected
            }
            return .blocked
        }
        let (ceiling, overflow) = accuracy.addingReportingOverflow(63)
        guard !overflow else { throw SeededRandom.RandomFailure.intervalOverflow }
        if try rng.between(0,Int64(max(1,ceiling)-1)) >= accuracy {
            switch try rng.between(0,11) { case 0:return .post; case 1:return .crossbar; case 2...5:return .over; default:return .wide }
        }
        if try !attackerWins(attempt,goalkeeper,rng:&rng) { return .saved }
        return valid ? .goal : .saved
    }
}
