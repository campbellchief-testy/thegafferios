import Foundation

/// Exact formation and positional suitability rules used by the local match kernels.
public enum LocalMatchRules {
    public static let supportedFormations = ["4-4-2","4-4-2-standard","4-4-2-diamond","4-4-2-wingers","4-4-2-cf","4-4-2-dm","4-4-2-am","4-2-3-1","4-2-3-1-cf","4-3-2-1","4-3-2-1-cf","4-3-3","3-4-3-standard","3-4-3-diamond","3-5-2","3-5-2-cf","4-5-1","5-3-2","5-4-1"]
    private static let formationRoles: [String:[String]] = [
        "4-4-2-wingers": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Left wing", "Centre midfield", "Centre midfield", "Right wing", "Striker", "Striker"],
        "4-4-2-diamond": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Defensive midfield", "Left midfield", "Right midfield", "Attacking midfield", "Centre forward", "Striker"],
        "4-4-2-cf": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Left midfield", "Centre midfield", "Centre midfield", "Right midfield", "Centre forward", "Centre forward"],
        "4-4-2-dm": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Left midfield", "Defensive midfield", "Centre midfield", "Right midfield", "Centre forward", "Striker"],
        "4-4-2-am": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Left midfield", "Centre midfield", "Attacking midfield", "Right midfield", "Centre forward", "Striker"],
        "4-3-3": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Centre midfield", "Defensive midfield", "Centre midfield", "Left wing", "Centre forward", "Right wing"],
        "3-4-3-standard": ["Goalkeeper", "Centre back", "Centre back", "Centre back", "Left midfield", "Centre midfield", "Centre midfield", "Right midfield", "Left wing", "Centre forward", "Right wing"],
        "3-4-3-diamond": ["Goalkeeper", "Centre back", "Centre back", "Centre back", "Defensive midfield", "Left midfield", "Right midfield", "Attacking midfield", "Left wing", "Centre forward", "Right wing"],
        "3-5-2": ["Goalkeeper", "Centre back", "Centre back", "Centre back", "Left midfield", "Centre midfield", "Defensive midfield", "Centre midfield", "Right midfield", "Centre forward", "Striker"],
        "3-5-2-cf": ["Goalkeeper", "Centre back", "Centre back", "Centre back", "Left midfield", "Centre midfield", "Defensive midfield", "Centre midfield", "Right midfield", "Centre forward", "Centre forward"],
        "4-5-1": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Left midfield", "Centre midfield", "Defensive midfield", "Centre midfield", "Right midfield", "Striker"],
        "5-3-2": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Centre back", "Right back", "Centre midfield", "Defensive midfield", "Centre midfield", "Centre forward", "Striker"],
        "5-4-1": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Centre back", "Right back", "Left midfield", "Centre midfield", "Centre midfield", "Right midfield", "Striker"],
        "4-2-3-1": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Defensive midfield", "Defensive midfield", "Left wing", "Attacking midfield", "Right wing", "Striker"],
        "4-2-3-1-cf": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Defensive midfield", "Defensive midfield", "Left wing", "Attacking midfield", "Right wing", "Centre forward"],
        "4-3-2-1": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Centre midfield", "Defensive midfield", "Centre midfield", "Attacking midfield", "Attacking midfield", "Striker"],
        "4-3-2-1-cf": ["Goalkeeper", "Left back", "Centre back", "Centre back", "Right back", "Centre midfield", "Defensive midfield", "Centre midfield", "Attacking midfield", "Attacking midfield", "Centre forward"],
    ]
    public static func roles(for formation: String) -> [String] {
        formationRoles[formation] ?? ["Goalkeeper","Left back","Centre back","Centre back","Right back","Left midfield","Centre midfield","Centre midfield","Right midfield","Centre forward","Striker"]
    }
    public static func unit(_ position: String) -> String {
        if ["Goalkeeper","Left back","Right back","Centre back"].contains(position) { return "defence" }
        if ["Left midfield","Centre midfield","Right midfield","Defensive midfield","Attacking midfield"].contains(position) { return "midfield" }
        return "attack"
    }
    public static func suitability(natural: String, assigned: String, formation: String? = nil, playerKey: Int? = nil, skill: String? = nil) -> (label: String, percent: Int) {
        let forwards = ["Centre forward","Striker"]
        if natural == assigned || ((formation?.hasPrefix("4-4-2") == true || formation?.hasPrefix("3-5-2") == true) && forwards.contains(natural) && forwards.contains(assigned)) { return ("Natural",100) }
        if natural == "Goalkeeper" || assigned == "Goalkeeper" { return ("Unsuitable",45) }
        let specialists = ["Attacking midfield","Defensive midfield"]
        if (natural == "Centre midfield" && specialists.contains(assigned)) || (assigned == "Centre midfield" && specialists.contains(natural)) {
            let rank = ["Ace":10,"Supremo":8,"Superb":7,"Excellent":6,"Very good":5,"Good":4,"Not bad":3,"Bad":2,"Terrible":1,"None":0][skill ?? ""] ?? 4
            let adaptability = rank + (((playerKey ?? 0)*37+11)%3)-1
            return adaptability >= 7 ? ("Accomplished",90) : adaptability >= 4 ? ("Competent",80) : ("Makeshift",65)
        }
        let families = [["Left back","Left midfield","Left wing"],["Right back","Right midfield","Right wing"],["Centre back","Centre midfield"],["Centre back","Defensive midfield","Centre midfield"],["Centre midfield","Defensive midfield","Attacking midfield"],["Attacking midfield","Centre forward"],forwards]
        if families.contains(where:{ $0.contains(natural) && $0.contains(assigned) }) { return ("Accomplished",90) }
        if unit(natural) == unit(assigned) { return ("Competent",80) }
        let units = ["defence","midfield","attack"]
        if abs(units.firstIndex(of:unit(natural))!-units.firstIndex(of:unit(assigned))!) == 1 { return ("Makeshift",65) }
        return ("Unsuitable",45)
    }
    public static func effectiveConfidence(_ input: Int) -> Int {
        let confidence = max(0,min(255,input)); return confidence >= 230 ? max(185,460-confidence) : confidence
    }
}

internal extension Dictionary where Key == String, Value == LocalJSONValue {
    func matchInt(_ key: String, default fallback: Int = 0) -> Int { self[key]?.integer.map(Int.init) ?? fallback }
    func matchString(_ key: String, default fallback: String = "") -> String { self[key]?.string ?? fallback }
    func matchBool(_ key: String, default fallback: Bool = false) -> Bool {
        guard case .bool(let value)? = self[key] else { return fallback }; return value
    }
}
