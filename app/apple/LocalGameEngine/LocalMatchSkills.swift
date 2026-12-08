import Foundation
import CryptoKit

public enum LocalMatchSkills {
    public enum Failure: Error { case malformedPlayer }
    public static func observedRating(_ ability: Int, assessmentSeed: Int, skillIndex: Int, form: Int = 128, confidence: Int = 128) -> Int {
        var rng = SeededRandom(seed:Int64(((assessmentSeed & 255)<<8)|(skillIndex & 255)))
        let error = Int((rng.next()>>8)%25)-12
        return max(0,min(255,ability+error+(form-128)/16+(confidence-128)/16))
    }
    public static func isWunderKid(_ player: [String:LocalJSONValue]) -> Bool {
        player.matchString("talent_tag") == "Wunder Kid" || ["late-superstar","wunder-kid"].contains(player.matchString("development_profile"))
    }
    public static func matchAbility(_ player: [String:LocalJSONValue]) -> Int {
        let ability = player.matchInt("ability")
        if !isWunderKid(player) { return ability }
        return min(255,ability+max(20,(max(ability,player.matchInt("potential",default:255))-ability)/4))
    }
    public static func attributes(_ player: [String:LocalJSONValue]) -> [String:Int] {
        let generated = LocalWorldPlayers.compact(["ability":player.matchInt("ability"),"position":player.matchString("position"),"skill_variant":player.matchInt("skill_variant",default:player.matchInt("assessment_seed")&15)])
        let bytes = Array(Data(base64Encoded:String(generated.dropFirst(2)))!)
        var result = Dictionary(uniqueKeysWithValues:LocalWorldPlayers.attributes.enumerated().map { ($0.element,Int(bytes[$0.offset])) })
        if player.matchString("development_profile") == "journeyman" {
            let identity = player.matchInt("assessment_seed",default:player.matchInt("player_key"))
            result[identity%2 == 0 ? "Finding space" : "Short passing"] = 100
        }
        var stored = player["attributes"]
        if let value = stored?.string, value.hasPrefix("1:") {
            let encoded = String(value.dropFirst(2)).filter { !" \t\r\n".contains($0) }
            let valid = encoded.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 43 || $0 == 47 || $0 == 61 }
            let padded = encoded + String(repeating:"=",count:(4-encoded.utf8.count%4)%4)
            if valid, let data = Data(base64Encoded:padded) { stored = .array(data.map { .integer(Int64($0)) }) }
            else { stored = nil }
        }
        for (index,name) in LocalWorldPlayers.attributes.enumerated() {
            let value = stored?.array.flatMap { index < $0.count ? $0[index] : nil } ?? stored?.object?[name]
            let numeric: Double?
            switch value {
            case .integer(let n):numeric = Double(n)
            case .number(let n):numeric = n
            case .string(let s):numeric = Double(s.trimmingCharacters(in:.whitespacesAndNewlines))
            default:numeric = nil
            }
            if let n = numeric, n.isFinite { result[name] = Int(max(1,min(100,n))) }
        }
        return result
    }
    public static func profile(_ player: [String:LocalJSONValue]) -> [String:String] {
        let seed = player["assessment_seed"]?.integer.map(Int.init) ?? LocalWorldClubRules.crc(player.matchString("name",default:"player"))
        let values = attributes(player)
        return Dictionary(uniqueKeysWithValues:LocalWorldPlayers.attributes.enumerated().map { index,name in
            let rating = observedRating(LocalPHPNumber.round(Double(values[name]!)*255/100),assessmentSeed:seed,skillIndex:index,form:player.matchInt("form",default:128),confidence:player.matchInt("confidence",default:128))
            return (name,LocalWorldPlayers.skill(rating))
        })
    }
    private static func stable(_ player: [String:LocalJSONValue], stream: String, range: Int) -> Int {
        let identity = player.matchInt("assessment_seed",default:player.matchInt("player_key"))
        let digest = Array(SHA256.hash(data:Data("\(stream):\(identity)".utf8)))
        let value = UInt32(digest[0])<<24 | UInt32(digest[1])<<16 | UInt32(digest[2])<<8 | UInt32(digest[3])
        return Int(value)%range
    }
    public static func experience(_ player: [String:LocalJSONValue]) -> Int {
        if player.matchString("development_profile") == "journeyman" { return 255 }
        if let value = player["experience"]?.integer { return max(0,min(255,Int(value))) }
        let age = max(14,min(31,player.matchInt("age",default:14)))
        let maturity = LocalPHPNumber.round(Double((age-14)*211)/17)
        let early = isWunderKid(player) ? LocalPHPNumber.round(Double(max(0,31-age)*70)/17) : 0
        return max(12,min(245,24+maturity+stable(player,stream:"experience",range:21)-10+early))
    }
    public static func leadership(_ player: [String:LocalJSONValue]) -> Int {
        if player.matchString("development_profile") == "journeyman" { return 255 }
        if let value = player["leadership"]?.integer { return max(0,min(255,Int(value))) }
        let age = max(14,min(27,player.matchInt("age",default:14))), ceiling = 90+stable(player,stream:"leadership",range:151)
        let early = isWunderKid(player) ? LocalPHPNumber.round(Double(max(0,27-age)*55)/13) : 0
        return min(245,20+LocalPHPNumber.round(Double((ceiling-20)*(age-14))/13)+early)
    }
    public static func influenceModifier(_ players: [[String:LocalJSONValue]]) -> Int {
        if players.isEmpty { return 0 }
        let e = players.map(experience), l = players.map(leadership)
        let averageE = LocalPHPNumber.round(Double(e.reduce(0,+))/Double(e.count)), averageL = LocalPHPNumber.round(Double(l.reduce(0,+))/Double(l.count))
        let value = LocalPHPNumber.round(Double(averageE)*0.45+Double(averageL)*0.25+Double(e.max()!)*0.20+Double(l.max()!)*0.10)
        return value >= 205 ? 2 : value >= 160 ? 1 : value < 70 ? -2 : value < 105 ? -1 : 0
    }
}
