import Foundation

/// Generates a new authoritative world locally from the pinned data and actual PHP rules.
public struct LocalWorldFactory {
    private let bundle: GameDataBundle
    public enum Failure: Error { case invalidOverride, nonPlayableManagedClub, invalidWorld }
    public init(bundle: GameDataBundle) { self.bundle = bundle }
    /// Overrides are approved club payloads keyed by immutable source name, never display name.
    public func create(baseSeed: Int64, humanClubName: String = "My Club", country: String = "England", clubOverrides: [String:LocalJSONValue] = [:]) throws -> LocalWorldState {
        var raw = try JSONSerialization.jsonObject(with:bundle.value.encoded()) as! [String:Any]
        if !clubOverrides.isEmpty { try apply(clubOverrides,to:&raw) }
        let squads = raw["squads"] as! [String:[[String:Any]]], metadata = raw["club_metadata"] as! [String:[String:Any]]
        let leagueClubs = raw["clubs"] as! [String:[String]], nonleague = raw["non_league"] as! [String:[String]]
        var catalogue: [(source:String,display:String,division:String)] = []
        for division in GameDataBundle.divisionOrder {
            for name in leagueClubs[division]! { catalogue.append((name,metadata[name]!["admin_name"] as? String ?? name,division)) }
        }
        for (category,division) in [("England","English non-league"),("Europe","European non-league")] {
            for name in nonleague[category]! { catalogue.append((name,metadata[name]!["admin_name"] as? String ?? name,division)) }
        }
        let found = catalogue.firstIndex { $0.display.utf8.elementsEqual(humanClubName.utf8) }, human = found ?? 0
        let expiry = try LocalWorldPlayers.expiryPlan(baseSeed,catalogue.map(\.source),squads)
        var clubs: [[String:Any]] = [], players: [[String:Any]] = []
        let allDivisions = GameDataBundle.divisionOrder + ["English non-league","European non-league"]
        for (key,entry) in catalogue.enumerated() {
            let squad = squads[entry.source]!, info = metadata[entry.source]!
            let rank = clubs.filter { $0["division"] as! String == entry.division }.count + 1
            let abilities = squad.prefix(11).map { $0["maximum_ability"] as! Int }
            let strength = max(32,min(240,abilities.reduce(0,+)/abilities.count))
            let reputation = info["admin_reputation"] as? String ?? LocalWorldClubRules.reputation(entry.source,entry.division,rank,strength)
            let divisionIndex = allDivisions.firstIndex(of:entry.division)!
            var tactics = LocalWorldClubRules.tactics
            let suppliedTactics = info["default_tactics"] as? [String:Any] ?? [:]
            for name in tactics.keys { if let value = suppliedTactics[name] as? String { tactics[name] = value } }
            let capacity = entry.source == "Rangers" ? 50000 : entry.source == "Celtic" ? 60000 : max(2500,42000-min(divisionIndex,4)*7000-rank*275)
            clubs.append(["club_key":key,"name":found == nil && key == human ? humanClubName : entry.display,"source_name":entry.source,"country":LocalWorldClubRules.country(info["country"] as! String,squad),"division":entry.division,"reputation":reputation,"strength":strength,"stadium_capacity":capacity,"chairman_profile":LocalWorldClubRules.chairman(entry.source,reputation,key),"default_formation":info["default_formation"] as? String ?? "4-4-2-standard","default_tactics":tactics,"opening_transfer_budget_minor_units":info["admin_opening_transfer_budget_minor_units"] ?? NSNull()])
            for (slot,source) in squad.enumerated() { players.append(LocalWorldPlayers.create(source,club:key,slot:slot,human:human,expiry:expiry[key])) }
        }
        var divisions: [[String:Any]] = [], fixtures: [[String:Any]] = []
        for division in GameDataBundle.divisionOrder {
            let keys = clubs.filter { $0["division"] as! String == division }.map { $0["club_key"] as! Int }
            divisions.append(["name":division,"country":division == "Euro Super League" ? "Europe" : "England","clubs":keys])
            fixtures += LocalWorldCompetitions.leagueFixtures(division,keys:keys)
        }
        guard let humanDivision = divisions.first(where:{ ($0["clubs"] as! [Int]).contains(human) }) else { throw Failure.nonPlayableManagedClub }
        let pool = clubs.indices.filter { $0 != human }
        var rng = SeededRandom.named(baseSeed:baseSeed,stream:"friendlies"), opponents: [Int] = []
        while opponents.count < 4 {
            let candidate = pool[Int(try rng.between(0,Int64(pool.count-1)))]
            if !opponents.contains(candidate) { opponents.append(candidate) }
        }
        let division = humanDivision["name"] as! String
        let budget = clubs[human]["opening_transfer_budget_minor_units"] as? Int ?? LocalWorldClubRules.openingBudget(division,LocalWorldClubRules.rank(clubs,human,division:division),(humanDivision["clubs"] as! [Int]).count,LocalWorldClubRules.rank(clubs,human),clubs.count)
        let cash = budget*3/2
        let payroll = players.filter { $0["club_key"] as! Int == human }.reduce(0) { $0 + (($1["contract"] as! [String:Any])["weekly_wage_minor_units"] as! Int) }
        let wageBudget = payroll*23/20
        let competitions = try LocalWorldCompetitions.initialize(seed:baseSeed,clubs:clubs,divisions:divisions,fixtures:&fixtures)
        var agents: [[String:Any]] = [
            ["free_agent_key":"fa-1","name":"Jamie Mercer","country":"England","position":"Centre midfield","age":25,"skill":"Good","ability":142,"former_club_reputation":"National","weekly_wage_minor_units":1250000,"compensation_minor_units":0],
            ["free_agent_key":"fa-2","name":"Robin Vale","country":"England","position":"Centre back","age":21,"skill":"Very good","ability":166,"former_club_reputation":"Continental","weekly_wage_minor_units":1900000,"compensation_minor_units":35000000]]
        for index in agents.indices {
            agents[index]["assessment_seed"] = 200+index
            agents[index]["skill_variant"] = (200+index)&15
            agents[index]["attributes"] = LocalWorldPlayers.compact(agents[index])
        }
        let tables: [[String:Any]] = divisions.flatMap { ($0["clubs"] as! [Int]).map { key in
            ["club_key":key,"played":0,"won":0,"drawn":0,"lost":0,"goals_for":0,"goals_against":0,"points":0]
        } }
        let world: [String:Any] = [
            "game_data_version":raw["version"]!,"game_data_checksum":raw["checksum"]!,"match_ruleset":"legacy_reconstructed_v1","country":country,"base_seed":baseSeed,
            "rng_streams":["world":Int(SeededRandom.named(baseSeed:baseSeed,stream:"world").state),"fixtures":Int(SeededRandom.named(baseSeed:baseSeed,stream:"fixtures").state),"results":Int(SeededRandom.named(baseSeed:baseSeed,stream:"results").state)],
            "calendar":["tick":0,"contract_tick":0,"season":1,"week":1,"stage":"pre-season","friendly_club_key":human,"friendly_opponents":opponents,"friendly_results":[],"replacement_friendly_pool":clubs.indices.filter { $0 != human && (clubs[$0]["strength"] as! Int) <= (clubs[human]["strength"] as! Int) }],
            "human_club_key":human,"clubs":clubs,"players":players,"divisions":divisions,"fixtures":fixtures,"tables":tables,"cups":competitions.cups,"european_competitions":competitions.europe,
            "playoffs":["Championship":NSNull(),"League One":NSNull(),"League Two":NSNull()],"national_exchange":["promoted":NSNull(),"relegated":NSNull()],
            "economy":["financial_model_version":2,"cash_minor_units":cash,"transfer_budget_minor_units":budget,"base_wage_budget_minor_units":wageBudget,"wage_budget_minor_units":wageBudget,"overdraft_limit_minor_units":try LocalWorldClubRules.overdraft(baseSeed,human,clubs[human]["reputation"] as! String),"embargo":false,"overdraft_review":["active":false,"listed_player_count":0,"warning":NSNull()],"registration_limit":25,"market_tick":0,"pending_bids":[],"incoming_offers":[["offer_key":"opening-offer","player_key":human*20+19,"club_key":human == 0 ? 1 : 0,"amount_minor_units":360000000,"status":"pending"]],"free_agents":agents,"ledger":[["tick":0,"category":"opening-balance","amount_minor_units":cash,"balance_minor_units":cash,"description":"Opening club balance"]],"transfer_history":[]]]
        return try LocalWorldState(state:LocalJSONValue.decode(JSONSerialization.data(withJSONObject:world,options:[.sortedKeys,.withoutEscapingSlashes])))
    }
    private func apply(_ overrides: [String:LocalJSONValue], to raw: inout [String:Any]) throws {
        var metadata = raw["club_metadata"] as! [String:[String:Any]]
        let allowed: Set<String> = ["name","default_formation","default_tactics","division","display_order","reputation","opening_transfer_budget_minor_units"]
        for source in overrides.keys.sorted() {
            guard var info = metadata[source], let payload = overrides[source]?.object,
                  Set(payload.keys).isSubset(of:allowed), payload["name"]?.string != nil, payload["default_formation"]?.string != nil else { throw Failure.invalidOverride }
            if let order = payload["display_order"], order.integer == nil { throw Failure.invalidOverride }
            if let budget = payload["opening_transfer_budget_minor_units"], budget != .null {
                guard let amount = budget.integer, amount >= 0, amount <= Int64.max / 3 else { throw Failure.invalidOverride }
            }
            for field in ["division","reputation"] {
                if let value = payload[field], value != .null, value.string == nil { throw Failure.invalidOverride }
            }
            if let tactics = payload["default_tactics"] {
                guard let fields = tactics.object, fields.values.allSatisfy({ $0.string != nil }) else { throw Failure.invalidOverride }
            }
            let fields = try JSONSerialization.jsonObject(with:LocalJSONValue.object(payload).encoded()) as! [String:Any]
            info["admin_name"] = fields["name"]!; info["default_formation"] = fields["default_formation"]!
            info["default_tactics"] = fields["default_tactics"] ?? []
            for field in ["division","display_order","reputation","opening_transfer_budget_minor_units"] { if let value = fields[field] { info["admin_"+field] = value } }
            if let reputation = info["admin_reputation"] as? String, !LocalWorldClubRules.reputations.contains(reputation) { throw Failure.invalidOverride }
            metadata[source] = info
        }
        var clubs = raw["clubs"] as! [String:[String]], nonleague = raw["non_league"] as! [String:[String]]
        var locations: [(String,String,Int)] = []
        // Source repository iterates the compiled dictionary's insertion order; ties sort by source name.
        for division in GameDataBundle.divisionOrder { for (index,name) in clubs[division]!.enumerated() { locations.append((name,division,index)) }; clubs[division] = [] }
        for (category,division) in [("England","English non-league"),("Europe","European non-league")] { for (index,name) in nonleague[category]!.enumerated() { locations.append((name,division,index)) }; nonleague[category] = [] }
        var grouped: [String:[(String,Int)]] = [:]
        for (name,division,order) in locations {
            let info = metadata[name]!, target = info["admin_division"] as? String ?? division
            guard (GameDataBundle.divisionOrder+["English non-league","European non-league"]).contains(target) else { throw Failure.invalidOverride }
            grouped[target,default:[]].append((name,info["admin_display_order"] as? Int ?? order))
        }
        for (division,entries) in grouped {
            let names = entries.sorted { $0.1 == $1.1 ? $0.0.utf8.lexicographicallyPrecedes($1.0.utf8) : $0.1 < $1.1 }.map { $0.0 }
            if division == "English non-league" { nonleague["England"] = names }
            else if division == "European non-league" { nonleague["Europe"] = names }
            else { guard names.count == 16 else { throw Failure.invalidOverride }; clubs[division] = names }
        }
        guard GameDataBundle.divisionOrder.allSatisfy({ clubs[$0]?.count == 16 }),
              nonleague["England"]?.count == 15, nonleague["Europe"]?.count == 81 else { throw Failure.invalidOverride }
        raw["club_metadata"] = metadata; raw["clubs"] = clubs; raw["non_league"] = nonleague; raw.removeValue(forKey:"checksum")
        func checksum(_ object: [String:Any]) throws -> String { try GameDataBundle.hash(LocalJSONValue.decode(JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.withoutEscapingSlashes])).encoded()) }
        raw["version"] = "next-world-v1-admin-" + (try checksum(raw)).prefix(12)
        raw["checksum"] = try checksum(raw)
    }
}
