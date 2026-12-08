import Foundation

internal enum LocalWorldPlayers {
    static let positions = ["Goalkeeper","Left back","Right back","Centre back","Left midfield","Centre midfield","Defensive midfield","Attacking midfield","Right midfield","Left wing","Right wing","Centre forward","Striker"]
    static let slots = ["Goalkeeper","Goalkeeper","Left back","Left back","Right back","Right back","Centre back","Centre back","Centre back","Left midfield","Defensive midfield","Centre midfield","Centre midfield","Right midfield","Attacking midfield","Left wing","Right wing","Centre forward","Striker","Striker"]
    static let attributes = ["Shot stopping","Goalkeeper one-on-one tackling","Handling crosses","Goal kicking","Penalty stopping","Tackling","Blocking","Marking","Clearing","Jumping","Short passing","Long passing","Crossing","Dribbling","First touch","Finding space","Shooting power","Shooting accuracy","Heading power","Heading accuracy","Penalty taking","Free-kick taking"]
    static func position(_ player: [String:Any], _ slot: Int) -> String {
        let value = player["seed_position"] as? String ?? ""
        return positions.contains(value) ? value : slots[slot]
    }
    static func family(_ position: String) -> String {
        switch position {
        case "Goalkeeper": return "goalkeeper"
        case "Left back","Right back": return "full-back"
        case "Centre back": return "centre-back"
        case "Left midfield","Right midfield","Left wing","Right wing": return "wide"
        case "Centre midfield","Defensive midfield","Attacking midfield": return "midfield"
        default: return "forward"
        }
    }
    struct Expiry { let slot: Int; let willLeave: Bool }
    static func expiryPlan(_ seed: Int64, _ names: [String], _ squads: [String:[[String:Any]]]) throws -> [Int:Expiry] {
        var rng = SeededRandom.named(baseSeed:seed,stream:"season-one-contract-expiries")
        var repeated = positions
        repeated.remove(at:Int(try rng.between(0,Int64(repeated.count-1))))
        var profiles = positions.enumerated().map { ($0.element,$0.offset % 3,true) }
        profiles += repeated.enumerated().map { ($0.element,($0.offset+1) % 3,false) }
        for index in stride(from:profiles.count-1,through:1,by:-1) { profiles.swapAt(index,Int(try rng.between(0,Int64(index)))) }
        var result: [Int:Expiry] = [:]
        for index in 0..<25 {
            let key = Int((Double(index) * Double(names.count-1) / 24).rounded(.toNearestOrAwayFromZero))
            let (target,band,leave) = profiles[index]
            let adults = squads[names[key]]!.enumerated().filter { ($0.element["age"] as! Int) >= 18 }
            var candidates = adults.filter { position($0.element,$0.offset) == target }
            if candidates.isEmpty { candidates = adults.filter { family(position($0.element,$0.offset)) == family(target) } }
            if candidates.isEmpty { candidates = adults }
            candidates.sort { l,r in
                let a = l.element["maximum_ability"] as! Int, b = r.element["maximum_ability"] as! Int
                return a == b ? l.offset < r.offset : a < b
            }
            let start = candidates.count*band/3
            let end = max(start+1,Int(ceil(Double(candidates.count*(band+1))/3)))
            let chosen = candidates[start + Int(try rng.between(0,Int64(end-start-1)))]
            result[key] = Expiry(slot:chosen.offset,willLeave:leave)
        }
        return result
    }
    static func skill(_ rating: Int) -> String {
        let limits = [230,205,180,155,130,105,80,55,25]
        let labels = ["Ace","Supremo","Superb","Excellent","Very good","Good","Not bad","Bad","Terrible","None"]
        return labels[limits.firstIndex { rating >= $0 } ?? 9]
    }
    static func observed(_ ability: Int, _ seed: Int, _ form: Int, _ confidence: Int) -> Int {
        var rng = SeededRandom(seed:Int64(((seed & 255)<<8)))
        return max(0,min(255,ability + Int((rng.next() >> 8) % 25)-12 + (form-128)/16 + (confidence-128)/16))
    }
    static func wage(_ ability: Int, _ age: Int, _ skill: String) -> Int {
        if age < 18 { return 25000 }
        let labels = ["Ace","Supremo","Superb","Excellent","Very good","Good","Not bad","Bad","Terrible","None"]
        let rows = [[230,255,7500000,10000000],[205,229,5000000,7500000],[180,204,3000000,5000000],[155,179,1800000,3000000],[130,154,800000,1400000],[105,129,400000,800000],[80,104,200000,400000],[55,79,100000,200000],[25,54,50000,100000],[0,24,25000,50000]]
        let row = rows[labels.firstIndex(of:skill) ?? 9]
        return row[2] + (row[3]-row[2])*(max(row[0],min(row[1],ability))-row[0])/max(1,row[1]-row[0])
    }
    static func compact(_ player: [String:Any]) -> String {
        let ability = max(0,min(255,player["ability"] as? Int ?? 0))
        let base = max(1,Int((Double(ability)*100/255).rounded(.toNearestOrAwayFromZero)))
        let position = player["position"] as? String ?? ""
        let g = position == "Goalkeeper", d = position.lowercased().contains("back"), m = position.lowercased().contains("midfield")
        let w = ["Left back","Right back","Left midfield","Right midfield","Left wing","Right wing"].contains(position)
        let a = ["Left wing","Right wing","Centre forward","Striker"].contains(position), t = ["Centre forward","Striker"].contains(position)
        let modifiers = [g ? 20 : -100,g ? 14 : -100,g ? 18 : -100,g ? 12 : -90,g ? 10 : -100,
            g ? -55 : d ? 16 : m ? -10 : -38,g ? -60 : d ? 18 : m ? -15 : -42,g ? -65 : d ? 17 : m ? -10 : -40,
            g ? 5 : d ? 16 : m ? -18 : -35,g ? 5 : d || t ? 12 : -15,g ? -35 : m ? 16 : d ? 2 : 6,
            g ? -25 : m ? 12 : d ? 3 : 4,g ? -70 : w ? 18 : -25,g ? -70 : m || a ? 12 : -25,g ? -55 : m || a ? 11 : -15,
            g ? -70 : a ? 16 : m ? 7 : -35,g ? -75 : a ? 17 : m ? -10 : -50,g ? -80 : a ? 20 : m ? -12 : -55,
            g ? -60 : d || t ? 13 : -25,g ? -60 : d || t ? 11 : -25,g ? -55 : a ? 12 : m ? 3 : -15,g ? -65 : m || a ? 10 : -20]
        let variant = max(0,min(15,player["skill_variant"] as? Int ?? ((player["assessment_seed"] as? Int ?? 0)&15)))
        let values = modifiers.enumerated().map { UInt8(max(1,min(100,base+$0.element+((variant*11+$0.offset*7)%13)-6))) }
        return "1:" + Data(values).base64EncodedString()
    }
    static func create(_ source: [String:Any], club: Int, slot: Int, human: Int, expiry: Expiry?) -> [String:Any] {
        let key = club*20+slot, ability = source["maximum_ability"] as! Int, age = source["age"] as! Int
        let position = position(source,slot), seed = source["database_code"] as! Int
        let form = 128+slot%17, confidence = 124+slot%13
        let skill = skill(observed(ability,seed,form,confidence))
        let isSelected = expiry?.slot == slot
        let seasonTwoSlot = slot - ((expiry != nil && slot > expiry!.slot) ? 1 : 0)
        let season = isSelected ? 1 : seasonTwoSlot < 1+((club*3+1)%4) ? 2 : 3+((club+slot)%3)
        var contract: [String:Any] = ["expires_tick":(season-1)*52+12+((club*13+slot*7)%40),"weekly_wage_minor_units":wage(ability,age,skill),"promised_role":slot<11 ? "First team" : "Squad player","renewal_cooldown_until_tick":NSNull()]
        if age < 18 { contract["youth_contract"] = true }
        var player: [String:Any] = ["player_key":key,"club_key":club,"source_player_id":source["source_player_id"]!,"name":source["name"]!,"source_name":source["source_name"]!,"country":source["country"]!,"position":position,"proficiency":"Natural","preferred_foot":["Left back","Left midfield","Left wing"].contains(position) ? "Left" : "Right","age":age,"ability":ability,"maximum_ability":ability,"database_code":seed,"skill_tier":source["skill_tier"]!,"skill_variant":source["skill_variant"]!,"legacy_profile_selector":(source["skill_variant"] as! Int)+1,"development_code":source["development_code"]!,"inferred_ability":source["inferred_ability"]!,"skill":skill,"potential":max(ability,min(255,source["potential_ability"] as? Int ?? ability+(source["development_code"] as! Int)%16)),"fitness":210+slot%46,"form":form,"confidence":confidence,"registered":true,"assessment_seed":seed,"contract":contract,"listed":club != human && key%7 == 0,"last_transfer_tick":NSNull()]
        if isSelected && expiry!.willLeave { player["seeded_ai_contract_departure"] = true }
        if let attributes = source["attributes"] as? [String:Int] { player["attributes"] = "1:" + Data(self.attributes.map { UInt8(max(1,min(100,attributes[$0] ?? 1))) }).base64EncodedString() }
        else { player["attributes"] = compact(player) }
        return player
    }
}
