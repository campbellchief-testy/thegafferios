import Foundation

public enum LocalPendingClubDecision {
    case renew(playerKey: Int, weeklyWage: Int, years: Int, signingFee: Int)
    case releaseExpired(playerKey: Int)
    case signTrialist(key: String), retainTrialist(key: String), releaseTrialist(key: String)
    internal var action: String {
        switch self { case .renew:return "renew"; case .releaseExpired:return "release-expired-player"; case .signTrialist:return "sign-trialist"; case .retainTrialist:return "retain-trialist"; case .releaseTrialist:return "release-trialist" }
    }
}
public struct LocalClubDecisionResult {
    public let state: LocalEconomyCommandState
    /// Computational before/after effect only; no fabricated match/weekly operation bindings or receipt identity.
    public let effect: LocalJSONValue
}
public enum LocalClubDecisionComputation {
    private typealias S = LocalIntervalEffectSupport
    private typealias V = LocalJSONValue
    public static func apply(state input: LocalEconomyCommandState, settledIntervalWorld: LocalWorldState, decision: LocalPendingClubDecision, catalogue: LocalCountryCatalogue) throws -> LocalClubDecisionResult {
        try S.admit(decision); try S.decisionContext(input.world,settledIntervalWorld)
        _ = try pendingTarget(world:input.world,decision:decision)
        var state: LocalEconomyCommandState
        switch decision {
        case let .renew(key,wage,years,fee): state = try LocalEconomyCommands.applyContractDecision(state:input,decision:.renew(playerKey:key,weeklyWage:wage,years:years,signingFee:fee))
        case let .releaseExpired(key): state = try LocalEconomyCommands.applyContractDecision(state:input,decision:.releaseExpired(playerKey:key))
        case let .signTrialist(key):
            try S.assertDomainAdmission(input.world)
            var career = LocalLivingCareer(world:input.world,catalogue:catalogue)
            try LocalLivingCommandSupport.signTrialist(&career,key:key)
            state = try LocalEconomyCommandState(world:career.snapshot(),rejectedOfferOrder:input.rejectedOfferOrder)
        case let .retainTrialist(key):
            try S.assertDomainAdmission(input.world)
            var career = LocalLivingCareer(world:input.world,catalogue:catalogue)
            try LocalLivingCommandSupport.retainTrialist(&career,key:key)
            state = try LocalEconomyCommandState(world:career.snapshot(),rejectedOfferOrder:input.rejectedOfferOrder)
        case let .releaseTrialist(key):
            try S.assertDomainAdmission(input.world)
            var career = LocalLivingCareer(world:input.world,catalogue:catalogue)
            try LocalLivingCommandSupport.releaseTrialist(&career,key:key)
            state = try LocalEconomyCommandState(world:career.snapshot(),rejectedOfferOrder:input.rejectedOfferOrder)
        }
        try S.decisionContext(state.world,settledIntervalWorld)
        return LocalClubDecisionResult(state:state,effect:try project(before:input.world,after:state.world,decision:decision))
    }
    public static func pendingTarget(world: LocalWorldState, decision: LocalPendingClubDecision) throws -> LocalJSONValue {
        try S.admit(decision)
        switch decision {
        case let .renew(key,_,_,_), let .releaseExpired(key):
            let players = try S.decisionRows(world.state["players"],reason:"Invalid saved decision player shape.")
            guard let player = players.first(where:{$0["player_key"] == .integer(Int64(key))}), player["club_key"] == world.state["human_club_key"] else { throw LocalIntervalComputationFailure.notCurrent("That contract decision is no longer pending for your club.") }
            let age = try S.decisionInteger(player["age"],minimum:0), expiry = try S.decisionInteger(player["contract"]?["expires_tick"],minimum:0), clock = try S.decisionInteger(world.state["calendar"]?["contract_tick"],minimum:0)
            guard age >= 18 && expiry <= clock else { throw LocalIntervalComputationFailure.notCurrent("Only your own expired senior contract can be resolved here.") }; return player
        case let .signTrialist(key), let .retainTrialist(key), let .releaseTrialist(key):
            let rows = try S.decisionRows(world.state["living"]?["youth"]?["trialists"],reason:"Invalid saved academy shape.")
            guard let trial = rows.first(where:{$0["trialist_key"] == .string(key)}) else { throw LocalIntervalComputationFailure.notCurrent("That academy decision is no longer pending.") }
            guard case let .bool(pending)? = trial["review_pending"] else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid academy review flag.") }
            _ = try S.decisionInteger(trial["trial_matches_remaining"],minimum:0); _ = try S.decisionInteger(trial["trial_matches_completed"],minimum:0)
            guard pending else { throw LocalIntervalComputationFailure.notCurrent("That academy decision is no longer pending.") }; return trial
        }
    }
    /// Full source computational projection with operation-binding echoes deliberately excluded from this non-owned API.
    public static func project(before: LocalWorldState, after: LocalWorldState, decision: LocalPendingClubDecision) throws -> LocalJSONValue {
        let target = try pendingTarget(world:before,decision:decision), cashBefore = try S.decisionInteger(before.state["economy"]?["cash_minor_units"]), cashAfter = try S.decisionInteger(after.state["economy"]?["cash_minor_units"])
        let afterPlayers = try S.decisionRows(after.state["players"],reason:"Invalid saved decision player shape.")
        var effect: [String:V] = ["action":.string(decision.action),"cash_before_minor_units":.integer(Int64(cashBefore)),"cash_after_minor_units":.integer(Int64(cashAfter)),"ledger_entries":.array([]),"expired_contract_count":.integer(0),"pending_academy_review_count":.integer(0),"player_key":.null,"player_present":.null,"contract":.null,"contract_outcome":.null,"trialist_key":.null,"trialist_present":.null,"trialist":.null,"new_player_key":.null,"academy_outcome":.null]
        var fee = 0
        switch decision {
        case let .renew(key,_,_,_), let .releaseExpired(key):
            let player = afterPlayers.first{$0["player_key"] == .integer(Int64(key))}, raw = after.state["economy"]?["last_contract_outcome"]
            guard let outcome = raw?.object, outcome["player_key"] == .integer(Int64(key)), outcome["player_name"] == target["name"], let status = outcome["status"]?.string,
                  (decision.action == "renew" ? ["agreed","rejected","failed"]:["released"]).contains(status) else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid actual contract outcome.") }
            let agreed = status == "agreed", released = ["failed","released"].contains(status)
            guard (player == nil) == released else { throw LocalIntervalComputationFailure.invalidEvidence("Contract outcome does not match saved squad.") }
            var contract: [String:V]?
            if released {
                let agents = try S.decisionRows(after.state["economy"]?["free_agents"],reason:"Invalid saved free-agent shape."), season = try S.decisionInteger(before.state["calendar"]?["season"],minimum:1)
                guard let agent = agents.first(where:{$0["free_agent_key"] == .string("expired-\(season)-\(key)")}), agent["name"] == target["name"] else { throw LocalIntervalComputationFailure.invalidEvidence("Released player is not a saved free agent.") }
            } else {
                guard let saved = player?["contract"]?.object else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid actual contract flag.") }
                let youth = S.coalesce(saved["youth_contract"],.bool(false))
                guard case .bool = youth else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid actual contract flag.") }
                contract = ["weekly_wage_minor_units":.integer(Int64(try S.decisionInteger(saved["weekly_wage_minor_units"],minimum:0))),"expires_tick":.integer(Int64(try S.decisionInteger(saved["expires_tick"],minimum:0))),"renewal_status":.string(try S.text(saved["renewal_status"],maximum:100,reason:"Invalid saved decision text.")),"renewal_attempts":.integer(Int64(try S.decisionInteger(S.coalesce(saved["renewal_attempts"],.integer(0)),minimum:0,maximum:3))),"youth_contract":youth]
                if case let .renew(_,wage,years,_) = decision, agreed {
                    let expiry = try S.add(S.decisionInteger(before.state["calendar"]?["contract_tick"],minimum:0),S.multiply(years,52))
                    guard contract!["weekly_wage_minor_units"] == .integer(Int64(wage)), contract!["expires_tick"] == .integer(Int64(expiry)) else { throw LocalIntervalComputationFailure.invalidEvidence("Agreed contract does not match explicit terms.") }
                }
                if !agreed {
                    guard contract!["weekly_wage_minor_units"] == target["contract"]?["weekly_wage_minor_units"], contract!["expires_tick"] == target["contract"]?["expires_tick"] else { throw LocalIntervalComputationFailure.invalidEvidence("Rejected offer changed existing contract terms.") }
                }
                effect["contract"] = .object(contract!)
            }
            let attempts = try S.decisionInteger(S.coalesce(outcome["attempts"],.integer(0)),minimum:0,maximum:3), remaining = try S.decisionInteger(S.coalesce(outcome["attempts_remaining"],.integer(0)),minimum:0,maximum:3)
            var normalized: [String:V] = ["status":.string(status),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(Int64(remaining))]
            for field in ["minimum_weekly_wage_minor_units","minimum_signing_fee_minor_units","agreed_weekly_wage_minor_units","agreed_contract_years","agreed_contract_games"] {
                let value = outcome[field]
                normalized[field] = value == nil || value == .null ? .null:.integer(Int64(try S.decisionInteger(value,minimum:field == "agreed_contract_years" ? 1:0,maximum:field == "agreed_contract_years" ? 5:S.maximum)))
            }
            let prior = try S.decisionInteger(S.coalesce(target["contract"]?["renewal_attempts"],.integer(0)),minimum:0,maximum:3)
            if case let .renew(_,wage,years,signingFee) = decision {
                guard attempts == prior+1, remaining == (agreed ? 0:3-attempts), (status == "failed") == (!agreed && attempts == 3) else { throw LocalIntervalComputationFailure.invalidEvidence("Actual renewal attempt outcome is inconsistent.") }
                if agreed {
                    guard normalized["agreed_weekly_wage_minor_units"] == .integer(Int64(wage)), normalized["agreed_contract_years"] == .integer(Int64(years)), normalized["agreed_contract_games"] == .integer(Int64(try S.multiply(years,52))), contract?["renewal_attempts"] == .integer(0), contract?["renewal_status"] == .string("agreed") else { throw LocalIntervalComputationFailure.invalidEvidence("Actual accepted outcome differs from saved offer terms.") }
                }
                if !agreed && !released {
                    guard contract?["renewal_attempts"] == .integer(Int64(attempts)), contract?["renewal_status"] == .string("rejected"), normalized["minimum_weekly_wage_minor_units"] == player?["contract"]?["renewal_minimum_wage_minor_units"] else { throw LocalIntervalComputationFailure.invalidEvidence("Actual rejected outcome differs from saved counteroffer.") }
                }
                fee = agreed ? signingFee:0
            } else if attempts != prior || remaining != 0 { throw LocalIntervalComputationFailure.invalidEvidence("Actual release lost the prior negotiation attempt count.") }
            normalized["message"] = .string(try S.text(outcome["message"],maximum:2048,reason:"Invalid saved decision text.")); normalized["player_name"] = .string(try S.text(outcome["player_name"],maximum:256,reason:"Invalid saved decision text."))
            effect["player_key"] = .integer(Int64(key)); effect["player_present"] = .bool(player != nil); effect["contract_outcome"] = .object(normalized)
        case let .signTrialist(key), let .retainTrialist(key), let .releaseTrialist(key):
            let trials = try S.decisionRows(after.state["living"]?["youth"]?["trialists"],reason:"Invalid saved academy shape."), trial = trials.first{$0["trialist_key"] == .string(key)}, retained = decision.action == "retain-trialist"
            guard (trial != nil) == retained else { throw LocalIntervalComputationFailure.invalidEvidence("Academy outcome does not match saved review queue.") }
            if retained {
                guard trial?["review_pending"] == .bool(false), trial?["trial_matches_remaining"] == target["trial_matches_remaining"], trial?["trial_matches_completed"] == target["trial_matches_completed"] else { throw LocalIntervalComputationFailure.invalidEvidence("Retained trial has changed without another match.") }
                effect["trialist"] = .object(["trial_matches_remaining":.integer(Int64(try S.decisionInteger(trial?["trial_matches_remaining"],minimum:1))),"trial_matches_completed":.integer(Int64(try S.decisionInteger(trial?["trial_matches_completed"],minimum:0))),"review_pending":.bool(false)])
            }
            let beforePlayers = try S.decisionRows(before.state["players"],reason:"Invalid saved decision player shape."), keys = beforePlayers.compactMap{$0["player_key"]}, newPlayers = afterPlayers.filter{!keys.contains($0["player_key"] ?? .null)}
            if decision.action == "sign-trialist" {
                guard newPlayers.count == 1, newPlayers[0]["name"] == target["name"], newPlayers[0]["club_key"] == after.state["human_club_key"], newPlayers[0]["contract"]?["youth_contract"] == .bool(true), newPlayers[0]["contract"]?["weekly_wage_minor_units"] == .integer(25000) else { throw LocalIntervalComputationFailure.invalidEvidence("Signed youth does not match saved trialist.") }
                effect["new_player_key"] = .integer(Int64(try S.decisionInteger(newPlayers[0]["player_key"],minimum:0)))
            } else if !newPlayers.isEmpty { throw LocalIntervalComputationFailure.invalidEvidence("Unexpected player registration during academy review.") }
            effect["trialist_key"] = .string(key); effect["trialist_present"] = .bool(trial != nil); effect["academy_outcome"] = .string(decision.action == "sign-trialist" ? "signed":retained ? "retained":"released")
        }
        guard let beforeLedger = before.state["economy"]?["ledger"]?.array, let afterLedger = after.state["economy"]?["ledger"]?.array else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid saved decision ledger shape.") }
        if fee == 0 {
            guard cashBefore == cashAfter, beforeLedger == afterLedger else { throw LocalIntervalComputationFailure.invalidEvidence("A no-fee decision changed the financial ledger.") }
        } else {
            guard let last = afterLedger.last, let entry = last.object, entry.count == 5, entry["category"] == .string("signing-on-fee"), entry["tick"] == before.state["economy"]?["market_tick"], entry["amount_minor_units"] == .integer(Int64(-fee)), entry["balance_minor_units"] == .integer(Int64(cashAfter)), cashAfter == (try S.subtract(cashBefore,fee)), Array((beforeLedger+[last]).suffix(260)) == afterLedger else { throw LocalIntervalComputationFailure.invalidEvidence("Signing fee is not the exact saved ledger effect.") }
            _ = try S.text(entry["description"],maximum:2048,reason:"Invalid saved decision text."); effect["ledger_entries"] = .array([last])
        }
        var expired = 0
        for player in afterPlayers where player["club_key"] == after.state["human_club_key"] {
            if let expiry = player["contract"]?["expires_tick"], expiry != .null, expiry.integer == nil { throw LocalIntervalComputationFailure.invalidEvidence("Unsupported saved expiry shape.") }
            if try LocalContractClock.isExpired(after,player:player) { expired += 1 }
        }
        var pending = 0
        for trial in try S.decisionRows(after.state["living"]?["youth"]?["trialists"],reason:"Invalid saved academy shape.") {
            guard case let .bool(review)? = trial["review_pending"] else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid saved review flag.") }; if review { pending += 1 }
        }
        effect["expired_contract_count"] = .integer(Int64(expired)); effect["pending_academy_review_count"] = .integer(Int64(pending))
        return .object(effect)
    }
}
