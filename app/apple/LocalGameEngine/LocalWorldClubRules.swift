import Foundation

// WorldFactory-reachable initialization rules, ported from PHP 3bb0dc5.
internal enum LocalWorldClubRules {
    static let reputations = ["World", "Continental", "National", "Regional", "Local", "Obscure", "Minnow"]
    static func reputation(_ source: String, _ division: String, _ rank: Int, _ strength: Int) -> String {
        if ["Liverpool","Manchester Utd","Arsenal","Chelsea","Rangers","Celtic","Real Madrid","Barcelona","Paris St Germain"].contains(source) { return "World" }
        if ["Tottenham H","Manchester City","Aston Villa"].contains(source) { return "Continental" }
        switch division {
        case "Premier League": return "National"
        case "Championship": return rank <= 6 ? "National" : rank <= 12 ? "Regional" : "Local"
        case "League One": return rank <= 4 ? "Regional" : rank <= 12 ? "Local" : "Obscure"
        case "League Two": return rank <= 4 ? "Local" : rank <= 12 ? "Obscure" : "Minnow"
        case "Euro Super League": return rank <= 4 ? "World" : rank <= 12 ? "Continental" : "National"
        case "English non-league": return rank <= 8 ? "Obscure" : "Minnow"
        default:
            let value = strength + 8
            return value >= 220 ? "World" : value >= 190 ? "Continental" : value >= 160 ? "National" : value >= 125 ? "Regional" : value >= 90 ? "Local" : value >= 55 ? "Obscure" : "Minnow"
        }
    }
    static func crc(_ text: String) -> Int {
        var value: UInt32 = 0xffffffff
        for byte in text.utf8 {
            value ^= UInt32(byte)
            for _ in 0..<8 { value = (value >> 1) ^ ((value & 1) == 1 ? 0xedb88320 : 0) }
        }
        return Int(value ^ 0xffffffff)
    }
    static func chairman(_ source: String, _ reputation: String, _ key: Int) -> [String: Any] {
        let fixed: [String: [Int]] = [
            "Manchester Utd":[24,94,52,62], "Chelsea":[20,96,42,54], "Tottenham H":[28,86,70,58],
            "Arsenal":[82,88,72,94], "Manchester City":[78,98,46,72], "Everton":[80,72,78,92],
            "Rangers":[76,90,68,74], "Celtic":[26,92,62,78], "Real Madrid":[18,100,38,70], "Barcelona":[18,100,38,70]]
        let seed = crc(source)
        let p = fixed[source] ?? [25 + seed % 61,45 + (seed / 7) % 51,35 + (seed / 13) % 56,25 + (seed / 19) % 71]
        let attitude = p[0] <= 39 ? "Impatient" : p[0] >= 70 ? "Patient" : "Balanced"
        let first = ["Arthur","Bernard","Charles","Douglas","Edward","Francis","George","Harold","Ian","James","Kenneth","Leonard","Michael","Nicholas","Peter","Richard","Stanley","Thomas","Victor","William"]
        let last = ["Ashcroft","Bannister","Cartwright","Davenport","Ellwood","Fairchild","Grantham","Hargreaves","Ingleby","Kershaw","Langford","Mortimer","Northwood","Pemberton","Redmayne","Sinclair","Thornley","Underwood","Whitmore","Yardley"]
        let score = ["World":90,"Continental":78,"National":65,"Regional":52,"Local":40,"Obscure":28,"Minnow":15][reputation,default:50] + (p[1]-50)/5 - (p[2]-50)/10 + crc("\(reputation)|\(p[1])|\(p[2])") % 13 - 6
        return ["chairman_name":first[key % 20] + " " + last[(key / 20) % 20], "wealth":score >= 88 ? "Mega rich" : score >= 70 ? "Rich" : score >= 50 ? "Comfortable" : score >= 30 ? "Modest" : "Miserly", "attitude":attitude,"patience":p[0],"ambition":p[1],"prudence":p[2],"youth_focus":p[3]]
    }
    static let tactics = ["positioning":"stay-back","possession":"keep-ball","passing":"short-passes","aggression":"avoid-injury","defence":"half-pitch","offside":"play-safe","marking":"zonal"]
    static func country(_ stored: String, _ squad: [[String: Any]]) -> String {
        guard stored == "Europe" else { return stored }
        var counts: [String:Int] = [:]
        for p in squad { let c = p["country"] as? String ?? "Unknown"; if !c.isEmpty && c != "Unknown" { counts[c,default:0] += 1 } }
        return counts.keys.sorted { counts[$0]! == counts[$1]! ? $0.utf8.lexicographicallyPrecedes($1.utf8) : counts[$0]! > counts[$1]! }.first ?? stored
    }
    static func rank(_ clubs: [[String:Any]], _ key: Int, division: String? = nil) -> Int {
        let sorted = clubs.filter { division == nil || $0["division"] as? String == division }.sorted { l,r in
            let a = [reputations.firstIndex(of:l["reputation"] as! String) ?? 6, -(l["strength"] as! Int),l["club_key"] as! Int]
            let b = [reputations.firstIndex(of:r["reputation"] as! String) ?? 6, -(r["strength"] as! Int),r["club_key"] as! Int]
            return a.lexicographicallyPrecedes(b)
        }
        return (sorted.firstIndex { $0["club_key"] as! Int == key } ?? sorted.count-1) + 1
    }
    static func openingBudget(_ division: String, _ rank: Int, _ size: Int, _ overall: Int, _ all: Int) -> Int {
        let bounds = ["Euro Super League":[12000000000,4000000000],"Premier League":[9000000000,1500000000],"Championship":[2800000000,600000000],"League One":[900000000,150000000]][division] ?? [250000000,20000000]
        let remaining = max(0,size-rank)
        let budget: Int
        if division == "Premier League" && rank <= 4 { budget = bounds[0] * [100,92,84,76][rank-1] / 100 }
        else {
            let top = division == "Premier League" ? bounds[0]*52/100 : bounds[0]
            let span = max(1,size-(division == "Premier League" ? 5 : 1))
            budget = bounds[1] + (top-bounds[1])*remaining*remaining/(span*span)
        }
        return ((budget * (92 + 16*(all-overall)/(all-1)) / 100) * 2) * 25 / 100
    }
    static func overdraft(_ seed: Int64, _ key: Int, _ reputation: String) throws -> Int {
        var rng = SeededRandom.named(baseSeed:seed,stream:"club-overdraft-\(key)")
        let base = ["World":1500000000,"Continental":1000000000,"National":700000000,"Regional":250000000,"Local":125000000,"Obscure":50000000,"Minnow":10000000][reputation]!
        let value = base * Int(try rng.between(950,1050))/1000
        let rounding = value >= 100000000 ? 10000000 : value >= 10000000 ? 5000000 : 1000000
        return max(10000000,(value + rounding/2)/rounding*rounding)
    }
}
