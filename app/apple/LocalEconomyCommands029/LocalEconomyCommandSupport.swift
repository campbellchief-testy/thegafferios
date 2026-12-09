import Foundation

internal enum LocalEconomyCommandSupport {
    typealias Failure = LocalEconomyCommands.Failure
    // Admission bounds keep inherited integer arithmetic defined; unsupported magnitudes never mutate caller state.
    static let limit = 1_000_000_000_000
    @discardableResult static func number(_ n: Int) throws -> Int { guard n >= -limit && n <= limit else { throw Failure.arithmeticOverflow }; return n }
    @discardableResult static func key(_ n: Int) throws -> Int { guard n >= 0 && n <= limit else { throw Failure.invalidArgument }; return n }
    @discardableResult static func text(_ s: String) throws -> String { guard s.utf8.count <= 4096 else { throw Failure.invalidArgument }; return s }
    static func integers(_ value: LocalJSONValue, depth: Int = 0, field: String = "") throws {
        guard depth <= 100 else { throw Failure.unsupportedState }
        switch value {
        case let .integer(n): if field != "base_seed" { guard n >= -Int64(limit) && n <= Int64(limit) else { throw Failure.unsupportedState } }
        case let .array(rows): guard rows.count <= 10000 else { throw Failure.unsupportedState }; for row in rows { try integers(row,depth:depth+1) }
        case let .object(rows): for (key,value) in rows { try integers(value,depth:depth+1,field:key) }
        default: break
        }
    }
    static func prepare(_ world: LocalWorldState) throws -> LocalEconomyState {
        guard let root = world.state.object, let players = root["players"]?.array, let clubs = root["clubs"]?.array,
              !clubs.isEmpty, players.allSatisfy({$0.object != nil}), clubs.allSatisfy({$0.object != nil}),
              let human = root["human_club_key"]?.integer, human >= 0 && human < clubs.count else { throw Failure.malformedWorld }
        try integers(world.state)
        if let value = root["calendar"], value != .null, value.object == nil { throw Failure.malformedWorld }
        if let divisions = root["divisions"] {
            guard let values = divisions.array else { throw Failure.malformedWorld }
            for value in values {
                guard let division = value.object, division["name"]?.string != nil, let keys = division["clubs"]?.array,
                      keys.allSatisfy({ guard let key = $0.integer else { return false }; return key >= 0 && key < clubs.count }) else { throw Failure.malformedWorld }
            }
        }
        if let living = root["living"], living != .null { guard living.object != nil else { throw Failure.malformedWorld } }
        for value in clubs { guard let c = value.object, c["name"]?.string != nil, c["reputation"]?.string != nil, c["division"]?.string != nil else { throw Failure.malformedWorld } }
        var playerKeys: Set<Int64> = []
        for value in players {
            guard let p = value.object, let club = p["club_key"]?.integer, club >= 0 && club < clubs.count,
                  let pk = p["player_key"]?.integer, pk >= 0, playerKeys.insert(pk).inserted, let age = p["age"]?.integer, age >= 0 && age <= 255,
                  let ability = p["ability"]?.integer, ability >= 0 && ability <= 255,
                  p["name"]?.string != nil, p["position"]?.string != nil, p["skill"]?.string != nil else { throw Failure.malformedWorld }
            if let contract = p["contract"], contract != .null {
                guard let values = contract.object else { throw Failure.malformedWorld }
                for field in ["weekly_wage_minor_units","expires_tick","expires_season","renewal_attempts","renewal_minimum_wage_minor_units","renewal_cooldown_until_tick"] {
                    if let value = values[field], value != .null, value.integer == nil { throw Failure.malformedWorld }
                }
            }
            for field in ["listed","registered","retiring_this_season"] { if let value = p[field], value != .null { guard case .bool = value else { throw Failure.malformedWorld } } }
            try supportedHistory(p["transfer_history"])
        }
        if let economy = root["economy"], economy != .null {
            guard let e = economy.object else { throw Failure.malformedWorld }
            for field in ["cash_minor_units","transfer_budget_minor_units","wage_budget_minor_units","base_wage_budget_minor_units","market_tick","financial_model_version","overdraft_limit_minor_units"] {
                if let value = e[field], value != .null, value.integer == nil { throw Failure.malformedWorld }
            }
            try supportedHistory(e["transfer_history"])
            for field in ["pending_bids","free_agents","free_agent_negotiations","incoming_offers","ledger","budget_allocations","computer_transfers","transfer_history"] {
                if let value = e[field], value != .null { guard let rows = value.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.malformedWorld } }
            }
            for field in ["budget_review","overdraft_review"] { if let value = e[field], value != .null, value.object == nil { throw Failure.malformedWorld } }
            if let values = e["shortlist_keys"] { guard let rows = values.array, rows.allSatisfy({$0.string != nil}) else { throw Failure.malformedWorld } }
            for field in ["pending_bids","free_agent_negotiations","incoming_offers"] {
                for value in e[field]?.array ?? [] {
                    guard let row = value.object else { throw Failure.malformedWorld }
                    if let status = row["status"], status != .null, status.string == nil { throw Failure.malformedWorld }
                    for name in ["player_key","club_key","market_tick","amount_minor_units","minimum_weekly_wage_minor_units","minimum_signing_fee_minor_units","agent_fee_minor_units","compensation_minor_units","renegotiation_count"] {
                        if let number = row[name], number != .null, number.integer == nil { throw Failure.malformedWorld }
                    }
                    if let flag = row["reputation_concern"], flag != .null { guard case .bool = flag else { throw Failure.malformedWorld } }
                }
            }
            for row in e["free_agents"]?.array ?? [] {
                guard row["free_agent_key"]?.string != nil, row["name"]?.string != nil, row["position"]?.string != nil,
                      let age = row["age"]?.integer, age >= 0 && age <= 255, let ability = row["ability"]?.integer, ability >= 0 && ability <= 255, row["skill"]?.string != nil else { throw Failure.malformedWorld }
            }
            for row in e["incoming_offers"]?.array ?? [] { if let buyer = row["club_key"]?.integer { guard buyer >= 0 && buyer < clubs.count else { throw Failure.malformedWorld } } }
        }
        try supportedHistory(root["living"]?["manager"]?["transfer_history"])
        var s = LocalEconomyState(root:root)
        try LocalWeeklyEconomy.ensure(&s)
        return s
    }
    static func supportedHistory(_ value: LocalJSONValue?) throws {
        // Existing ensure/record helpers consume list histories. Refuse unsupported associative history instead of dropping fields.
        guard let value, value != .null else { return }
        if let object = value.object, !object.isEmpty { throw Failure.unsupportedState }
        if value.array == nil && value.object == nil { throw Failure.malformedWorld }
    }
    static func compact(_ s: inout LocalEconomyState) {
        func report(_ v: LocalJSONValue) -> LocalJSONValue { guard var r = v.object else { return v }; r.removeValue(forKey:"frames"); return .object(r) }
        func collection(_ v: LocalJSONValue) -> LocalJSONValue { if let r = v.array { return .array(r.map(report)) }; if let r = v.object { return .object(r.mapValues(report)) }; return v }
        var root = s.root
        if let reports = root["match_reports"] { root["match_reports"] = collection(reports) }
        if var calendar = root["calendar"]?.object, let reports = calendar["friendly_match_reports"] { calendar["friendly_match_reports"] = collection(reports); root["calendar"] = .object(calendar) }
        s.root = root
    }
    static func playerIndex(_ s: LocalEconomyState, _ key: Int) throws -> Int {
        try self.key(key)
        guard let i = s.players.firstIndex(where:{$0.matchInt("player_key") == key}) else { throw Failure.business("The selected player no longer exists.") }; return i
    }
    static func coalesce(_ value: LocalJSONValue?, _ fallback: LocalJSONValue) -> LocalJSONValue { guard let value, value != .null else { return fallback }; return value }
    static func wage(_ p: LocalEconomyObject) -> Int { LocalWorldPlayers.wage(p.matchInt("ability"),p.matchInt("age"),p.matchString("skill",default:LocalWorldPlayers.skill(p.matchInt("ability")))) }
    static func funds(_ s: LocalEconomyState) -> Int { let reserved = LocalMarketViewRules.reserved(s); return max(0,min(s.economy.matchInt("transfer_budget_minor_units")-reserved,s.economy.matchInt("cash_minor_units")-reserved)) }
    static func signingStatus(_ s: LocalEconomyState) throws -> String {
        let counts = LocalPlayerViews.counts(try LocalWorldState(state:.object(s.root)))
        guard counts.total < 35 else { throw Failure.business("The club squad is full. You may have up to 35 players across the main and reserve squads.") }; return counts.main >= 25 ? "reserve" : "main"
    }
    static func move(_ s: inout LocalEconomyState, key: Int, status: String) throws {
        try self.key(key)
        guard let index = s.players.firstIndex(where:{$0.matchInt("player_key") == key}), s.players[index].matchInt("club_key") == s.human else { throw Failure.business("Only a player at your current club can change squads.") }
        let p = s.players[index]
        guard p.matchBool("registered",default:true) else { throw Failure.business("Only a registered player can change squads.") }
        guard p.matchString("squad_status",default:"main") != status else { throw Failure.business(status == "main" ? "The player is already in the main squad." : "The player is already in the reserve squad.") }
        if status == "main", LocalPlayerViews.counts(try LocalWorldState(state:.object(s.root))).main >= 25 { throw Failure.business("The main squad is full. Move a player to the reserves before adding another to the 25-player main squad.") }
        s.players[index]["squad_status"] = .string(status)
    }
    static func covenant(_ s: LocalEconomyState, wage: Int) throws {
        let limits = LocalMarketViewRules.budget(s).object!
        guard limits.matchInt("weekly_payroll_minor_units")+wage <= limits.matchInt("maximum_wage_budget_minor_units") else { throw Failure.business("The chairman has blocked this signing because it would breach the club's wage covenant of 125% of the season's base wage budget.") }
    }
    static func clearAlert(_ s: inout LocalEconomyState, name: String) {
        var root = s.root, calendar = s.calendar
        calendar["expired_contracts"] = .array((calendar["expired_contracts"]?.array ?? []).filter{$0.string != name}); root["calendar"] = .object(calendar); s.root = root
    }
    static func renew(_ s: inout LocalEconomyState, key: Int, wage: Int, years: Int, fee: Int) throws {
        try number(wage); try number(years); try number(fee)
        let i = try playerIndex(s,key); var p = s.players[i], c = p["contract"]?.object ?? [:]
        guard p.matchInt("club_key") == s.human else { throw Failure.business("Only your own player can be offered a renewal.") }
        guard p.matchInt("age") >= 18 else { throw Failure.business("Youth contracts cannot be extended. Senior contract talks begin when the player turns 18.") }
        let prior = c.matchInt("renewal_attempts")
        guard c["renewal_status"] != .string("failed") && prior < 3 else { throw Failure.business("Contract talks have ended without agreement.") }
        let minimum = LocalContractDecisions.renewalDemand(s,player:p), minimumFee = LocalContractDecisions.renewalSigningFee(s,player:p), attempts = prior+1
        if try !LocalTransferNegotiations.accepts(s,player:p,demand:minimum,offer:wage,role:c.matchString("promised_role",default:"Squad player")) || fee < minimumFee {
            let final = attempts >= 3, expired = try LocalContractClock.isExpired(LocalWorldState(state:.object(s.root)),player:.object(p))
            c["renewal_attempts"] = .integer(Int64(attempts)); c["renewal_status"] = .string(final ? "failed":"rejected"); c["renewal_minimum_wage_minor_units"] = .integer(Int64(minimum*21/20))
            if final && !expired { c["renewal_cooldown_until_tick"] = .integer(Int64(s.tick+4)) }
            p["contract"] = .object(c); s.players[i] = p
            s.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(key)),"player_name":p["name"]!,"status":.string(final ? "failed":"rejected"),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(Int64(3-attempts)),"minimum_weekly_wage_minor_units":c["renewal_minimum_wage_minor_units"]!,"minimum_signing_fee_minor_units":.integer(Int64(LocalContractDecisions.renewalSigningFee(s,player:p))),"message":.string(final ? (expired ? "Contract talks have broken down. The player will leave the club.":"Contract talks have broken down. The player will not negotiate again for several weeks."):"The player rejected the offer and has increased their demands.")])
            if final && expired { try detach(&s,index:i,expired:true) }; return
        }
        guard (1...5).contains(years) else { throw Failure.business("Contract length must be between one and five seasons.") }
        guard fee <= funds(s) else { throw Failure.business("The club does not have enough available transfer funds to pay the signing-on fee.") }
        if fee > 0 { s.post("signing-on-fee",-fee,"Renewal signing-on fee for "+p.matchString("name")); s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")-fee)) }
        c["weekly_wage_minor_units"] = .integer(Int64(wage)); c["expires_tick"] = .integer(Int64(try LocalContractClock.expiryAfterYears(LocalWorldState(state:.object(s.root)),years:years))); c["renewal_cooldown_until_tick"] = .null; c["renewal_attempts"] = .integer(0); c["renewal_status"] = .string("agreed"); c["youth_contract"] = .bool(false); c.removeValue(forKey:"renewal_minimum_wage_minor_units"); p["contract"] = .object(c); s.players[i] = p
        clearAlert(&s,name:p.matchString("name"))
        let remaining = try LocalContractClock.gamesRemaining(LocalWorldState(state:.object(s.root)),player:.object(p))
        s.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(key)),"player_name":p["name"]!,"status":.string("agreed"),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(0),"minimum_weekly_wage_minor_units":.integer(Int64(minimum)),"minimum_signing_fee_minor_units":.integer(Int64(minimumFee)),"agreed_weekly_wage_minor_units":.integer(Int64(wage)),"agreed_contract_years":.integer(Int64(years)),"agreed_contract_games":.integer(Int64(remaining)),"message":.string("The player has agreed a new contract.")])
    }
    static func releaseExpired(_ s: inout LocalEconomyState, key: Int) throws {
        let i = try playerIndex(s,key), p = s.players[i]
        guard p.matchInt("club_key") == s.human, try LocalContractClock.isExpired(LocalWorldState(state:.object(s.root)),player:.object(p)) else { throw Failure.business("Only an expired contract can be released this way.") }
        try detach(&s,index:i,expired:true)
        s.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(key)),"player_name":p["name"]!,"status":.string("released"),"attempts":.integer(Int64((p["contract"]?.object ?? [:]).matchInt("renewal_attempts"))),"attempts_remaining":.integer(0),"minimum_weekly_wage_minor_units":.integer(Int64(LocalContractDecisions.renewalDemand(s,player:p))),"minimum_signing_fee_minor_units":.integer(Int64(LocalContractDecisions.renewalSigningFee(s,player:p))),"message":.string("The player has left the club at the end of their contract.")])
    }
    static func release(_ s: inout LocalEconomyState, key: Int) throws {
        let i = try playerIndex(s,key), p = s.players[i]
        guard p.matchInt("club_key") == s.human else { throw Failure.business("Only one of your own players can be released.") }
        let remaining = try LocalContractClock.gamesRemaining(LocalWorldState(state:.object(s.root)),player:.object(p)), cost = try product(remaining,(p["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units",default:wage(p)))
        guard cost <= funds(s) else { throw Failure.business("The club does not have enough available transfer funds to pay the player’s remaining wages.") }
        try detach(&s,index:i,expired:false,cost:cost); prune(&s)
    }
    static func product(_ x: Int,_ y: Int) throws -> Int { let (v,o) = x.multipliedReportingOverflow(by:y); guard !o else { throw Failure.arithmeticOverflow }; return v }
    static func detach(_ s: inout LocalEconomyState, index: Int, expired: Bool, cost: Int = 0) throws {
        let key = s.players[index].matchInt("player_key")
        try s.recordTransfer(key:key,from:s.clubs[s.human].matchString("name"),to:"Free agent",amount:0,forced:!expired)
        let p = s.players[index]
        if !expired && cost > 0 { s.post("contract-release",-cost,"Remaining contract paid to "+p.matchString("name")); s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")-cost)) }
        var agent: LocalEconomyObject = ["free_agent_key":.string(expired ? "expired-\(s.calendar.matchInt("season"))-\(key)":"released-\(s.calendar.matchInt("season"))-\(s.tick)-\(key)"),"name":p["name"]!,"country":coalesce(p["country"],.string("England")),"position":p["position"]!,"age":p["age"]!,"skill":p["skill"]!,"ability":p["ability"]!,"former_club_reputation":s.clubs[s.human]["reputation"]!,"assessment_seed":coalesce(p["assessment_seed"],.integer(Int64(key))),"weekly_wage_minor_units":.integer(Int64(expired ? LocalContractDecisions.renewalDemand(s,player:p):(p["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units",default:wage(p)))),"compensation_minor_units":.integer(0),"transfer_history":.array(LocalEconomyState.history(p["transfer_history"])),"player_history":.array(LocalPublicViews.history(p["player_history"]))]
        if p.matchBool("retiring_this_season") || p.matchInt("age")+1 >= 36+key%3 { agent["retiring_this_season"] = .bool(true) }
        for field in ["development_profile","talent_tag"] { if let value = p[field], value != .null { agent[field] = value } }
        var agents = s.economy["free_agents"]?.array ?? []; agents.append(.object(agent)); s.economy["free_agents"] = .array(agents)
        s.players.remove(at:index); clearAlert(&s,name:p.matchString("name"))
    }
    static func prune(_ s: inout LocalEconomyState) {
        s.economy["incoming_offers"] = .array((s.economy["incoming_offers"]?.array ?? []).filter { row in
            guard (row["status"]?.string ?? "pending") == "pending", let key = row["player_key"]?.integer, let buyer = row["club_key"]?.integer,
                  buyer >= 0 && buyer < s.clubs.count, let p = s.players.first(where:{$0["player_key"]?.integer == key && $0.matchInt("club_key") == s.human && $0.matchInt("age") >= 18}) else { return false }
            return LocalTransferPricing.willConsider(s,player:p,buyer:Int(buyer))
        })
    }
    static func list(_ s: inout LocalEconomyState, key: Int, listed: Bool) throws {
        let i = try playerIndex(s,key)
        guard s.players[i].matchInt("club_key") == s.human else { throw Failure.business("Only your players can be listed.") }
        if !listed && s.economy.matchInt("cash_minor_units") < -s.economy.matchInt("overdraft_limit_minor_units") { throw Failure.business("The chairman will not allow players to be withdrawn from the transfer list until the club is back within its overdraft limit.") }
        if listed && s.players[i].matchInt("age") < 18 { throw Failure.business("Players under 18 cannot be transfer listed or receive transfer offers.") }
        s.players[i]["listed"] = .bool(listed)
    }
    static func shortlist(_ s: inout LocalEconomyState, key: String, add: Bool) throws {
        try text(key); var keys = s.economy["shortlist_keys"]?.array ?? []
        if !add { s.economy["shortlist_keys"] = .array(keys.filter{$0 != .string(key)}); return }
        if keys.contains(.string(key)) { return }
        let player = key.hasPrefix("player-") ? s.players.first{"player-\($0.matchInt("player_key"))" == key && $0.matchInt("club_key") != s.human} : (s.economy["free_agents"]?.array ?? []).compactMap(\.object).first{"free-"+$0.matchString("free_agent_key") == key}
        guard let p = player, p.matchInt("age") >= 18 else { throw Failure.business("Only available senior transfer targets can be added to the shortlist.") }
        guard keys.count < 6 else { throw Failure.business("Compare up to six players. Remove a player before adding another.") }
        keys.append(.string(key)); s.economy["shortlist_keys"] = .array(keys)
    }
    static func reviewed(_ offers: LocalJSONValue?, keys: [String]) throws -> LocalJSONValue {
        guard var rows = offers?.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.malformedWorld }
        for key in keys {
            try text(key)
            guard let i = rows.firstIndex(where:{$0["offer_key"] == .string(key)}), rows[i]["status"] == .string("pending") else { throw Failure.business("One of these offers is no longer available. Refresh the offers before reviewing them.") }
            var row = rows[i].object!; row["reviewed"] = .bool(true); rows[i] = .object(row)
        }
        return .array(rows)
    }
    static func review(_ s: inout LocalEconomyState, keys: [String]) throws { s.economy["incoming_offers"] = try reviewed(s.economy["incoming_offers"],keys:keys) }
    static func offer(_ s: inout LocalEconomyState, key: String, accept: Bool, rejectedOfferOrder: inout [String]) throws {
        try text(key); var rows = s.economy["incoming_offers"]?.array ?? []
        guard let i = rows.firstIndex(where:{$0["offer_key"] == .string(key)}), rows[i]["status"] == .string("pending"), let offer = rows[i].object else { throw Failure.business("That offer is no longer available.") }
        if !accept {
            let rejectionKey = "\(s.human)-\(offer.matchInt("player_key"))"
            let value: LocalJSONValue = .object(["managed_matches_played":.integer(Int64(s.managedMatches)),"amount_minor_units":.integer(Int64(offer.matchInt("amount_minor_units")))])
            // PHP unsets/reinserts before taking the final100 in the caller-supplied source insertion order.
            let old = try LocalEconomyCommandState.rejectedRows(s.economy["rejected_offers"])
            guard Set(rejectedOfferOrder).count == rejectedOfferOrder.count, Set(rejectedOfferOrder) == Set(old.keys) else { throw Failure.invalidArgument }
            var order = rejectedOfferOrder.filter{$0 != rejectionKey}; order.append(rejectionKey)
            order = Array(order.suffix(100)); var rejected: LocalEconomyObject = [:]
            for key in order {
                if key == rejectionKey { rejected[key] = value }
                else { guard let retained = old[key] else { throw Failure.malformedWorld }; rejected[key] = retained }
            }
            s.economy["rejected_offers"] = .object(rejected); rejectedOfferOrder = order
            rows.remove(at:i); s.economy["incoming_offers"] = .array(rows); return
        }
        let pi = try playerIndex(s,offer.matchInt("player_key")), p = s.players[pi]
        guard p.matchInt("club_key") == s.human else { throw Failure.business("The player has already left the club.") }
        guard p.matchInt("age") >= 18 else { throw Failure.business("Players under 18 cannot be sold through the transfer market.") }
        let buyer = offer.matchInt("club_key"), amount = offer.matchInt("amount_minor_units")
        guard s.clubs.indices.contains(buyer) else { throw Failure.malformedWorld }
        s.players[pi]["club_key"] = offer["club_key"]!; s.players[pi].removeValue(forKey:"squad_status"); s.players[pi]["listed"] = .bool(false); s.players[pi]["last_transfer_tick"] = s.economy["market_tick"]!
        s.post("player-sale",amount,"Sold "+p.matchString("name")); s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")+amount))
        try s.recordTransfer(key:p.matchInt("player_key"),from:s.clubs[s.human].matchString("name"),to:s.clubs[buyer].matchString("name"),amount:amount)
        rows.remove(at:i); s.economy["incoming_offers"] = .array(rows)
    }
    static func reallocate(_ s: inout LocalEconomyState) throws {
        let r = LocalMarketViewRules.reallocation(s).object!
        guard r.matchBool("eligible") else { throw Failure.business("The club is not currently over its wage budget.") }
        guard r.matchBool("within_seasonal_limit") else { throw Failure.business("The wage budget cannot exceed 125% of the season's base wage budget.") }
        guard r.matchBool("affordable") else { throw Failure.business("The remaining transfer budget cannot cover the wage shortfall for the rest of the season.") }
        s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")-r.matchInt("cost_minor_units")))
        s.economy["wage_budget_minor_units"] = .integer(Int64(s.economy.matchInt("wage_budget_minor_units")+r.matchInt("weekly_shortfall_minor_units")))
        var review = s.economy["budget_review"]?.object ?? [:]
        review.merge(["weekly_payroll_minor_units":s.economy["wage_budget_minor_units"]!,"wage_overage_minor_units":.integer(0),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string("within-budget"),"warning":.null,"last_reallocation_minor_units":r["cost_minor_units"]!]){_,new in new}; s.economy["budget_review"] = .object(review)
    }
    static func allocate(_ s: inout LocalEconomyState, direction: LocalEconomyBudgetDirection, amount: Int) throws {
        try number(amount)
        guard amount >= 1 else { throw Failure.business("Choose a weekly wage-budget amount greater than zero.") }
        let limits = LocalMarketViewRules.budget(s).object!, equivalent = try product(amount,limits.matchInt("weeks_remaining"))
        switch direction {
        case .transferToWage:
            guard amount <= limits.matchInt("seasonal_wage_budget_headroom_minor_units") else { throw Failure.business("The wage budget cannot exceed 125% of the season's base wage budget.") }
            guard amount <= limits.matchInt("max_transfer_to_wage_weekly_minor_units") else { throw Failure.business("The available transfer budget cannot support that wage-budget increase.") }
            s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")-equivalent)); s.economy["wage_budget_minor_units"] = .integer(Int64(s.economy.matchInt("wage_budget_minor_units")+amount))
        case .wageToTransfer:
            guard amount <= limits.matchInt("max_wage_to_transfer_weekly_minor_units") else { throw Failure.business("The wage budget cannot be reduced below the club's current weekly payroll.") }
            s.economy["wage_budget_minor_units"] = .integer(Int64(s.economy.matchInt("wage_budget_minor_units")-amount)); s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")+equivalent))
        }
        var entries = s.economy["budget_allocations"]?.array ?? []; entries.append(.object(["tick":.integer(Int64(s.tick)),"direction":.string(direction.rawValue),"weekly_wage_amount_minor_units":.integer(Int64(amount)),"transfer_amount_minor_units":.integer(Int64(equivalent))])); s.economy["budget_allocations"] = .array(Array(entries.suffix(20)))
        try LocalWeeklyEconomy.enforceWages(&s,payroll:limits.matchInt("weekly_payroll_minor_units"))
    }
}
