import Foundation

internal enum LocalTransferPricing {
    static func valuation(_ player: LocalEconomyObject) -> Int {
        let skill = player.matchString("skill",default:LocalWorldPlayers.skill(player.matchInt("ability")))
        let labels = ["Ace","Supremo","Superb","Excellent","Very good","Good","Not bad","Bad","Terrible","None"]
        let rows = [[230,255,1000000000,1250000000],[205,229,800000000,950000000],[180,204,500000000,650000000],[155,179,320000000,450000000],[130,154,140000000,240000000],[105,129,70000000,130000000],[80,104,30000000,65000000],[55,79,10000000,28000000],[25,54,1000000,9000000],[0,24,100000,900000]]
        let row = rows[labels.firstIndex(of:skill) ?? 9], ability = max(row[0],min(row[1],player.matchInt("ability")))
        let value = row[2]+(row[3]-row[2])*(ability-row[0])/max(1,row[1]-row[0]), age = player.matchInt("age")
        let basis = age <= 20 ? 9000 : age <= 29 ? 10000 : [30:9200,31:8400,32:7600,33:6800,34:6000][age] ?? 5000
        return max(200000,(value*basis/10000)*2)
    }
    static func asking(_ player: LocalEconomyObject, club: LocalEconomyObject, tick: Int) -> Int {
        let value = valuation(player)
        if player["listed"] == .bool(true) { return value }
        let age = player.matchInt("age"), agePremium = age <= 21 ? 35 : age <= 25 ? 30 : age <= 29 ? 25 : age <= 32 ? 15 : 10
        let remaining = max(0,(player["contract"]?.object ?? [:]).matchInt("expires_tick",default:tick)-tick), years = (remaining+51)/52
        let contract = years >= 4 ? 15 : years == 3 ? 10 : years == 2 ? 5 : 0
        let reputation = ["World":15,"Continental":10,"National":5][club.matchString("reputation",default:"Local")] ?? 0
        return value*(100+agePremium+contract+reputation)/100
    }
    static func standing(_ reputation: String) -> Int { ["World":6,"Continental":5,"National":4,"Regional":3,"Local":2,"Obscure":1][reputation] ?? 0 }
    static func willConsider(_ state: LocalEconomyState, player: LocalEconomyObject, buyer: Int) -> Bool {
        let seller = player.matchInt("club_key")
        guard player.matchInt("age") >= 18, buyer != seller, state.clubs.indices.contains(seller), state.clubs.indices.contains(buyer) else { return false }
        let selling = standing(state.clubs[seller].matchString("reputation")), buying = standing(state.clubs[buyer].matchString("reputation"))
        let ambition = max(0,min(100,(state.clubs[buyer]["chairman_profile"]?.object ?? [:]).matchInt("ambition",default:50)))
        if player.matchInt("age") < 28 && (buying < selling-1 || (buying == selling-1 && ambition < 60)) { return false }
        let ceiling = [6:255,5:220,4:185,3:160,2:135,1:110][buying] ?? 85
        return player.matchInt("ability") <= min(255,ceiling+max(0,(ambition-40)/4))
    }
}
