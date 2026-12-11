import Foundation

public struct LocalWeeklyIntervalResult {
    public let world: LocalWorldState
    public let finance: LocalJSONValue
    /// Candidate ledger projection only: original report identity and operation ownership were not checked.
    public let ledgerEffect: LocalJSONValue
}
public enum LocalWeeklyIntervalComputation {
    public static func settle(current: LocalWorldState, originalMatchWorld: LocalWorldState, sourceMatchOperationID: String) throws -> LocalWeeklyIntervalResult {
        typealias S = LocalIntervalEffectSupport
        try S.assertIntervalWorld(current); try S.assertIntervalWorld(originalMatchWorld)
        let status=current.state["living"]?["manager"]?["status"]?.string
        guard S.sameInterval(current,originalMatchWorld,includeMarket:true), ["employed","unemployed"].contains(status) else { throw LocalIntervalComputationFailure.notCurrent("Accounts for this original match are no longer an unsettled current interval.") }
        // Reuse actual rule admission before inherited unchecked arithmetic. No game state is normalized here.
        try S.assertDomainAdmission(current)
        var world = current; let finance = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
        let effect = try projectLedger(world:world,originalMatchWorld:originalMatchWorld,sourceMatchOperationID:sourceMatchOperationID)
        guard effect["opening_balance_minor_units"] == finance["opening_balance"], effect["closing_balance_minor_units"] == finance["closing_balance"] else { throw LocalIntervalComputationFailure.invalidEvidence("The actual weekly ledger is incomplete.") }
        return LocalWeeklyIntervalResult(world:world,finance:finance,ledgerEffect:effect)
    }
    /// Does not implement retained report identity or the immutable owned receipt checks from the source wrapper.
    public static func projectLedger(world: LocalWorldState, originalMatchWorld: LocalWorldState, sourceMatchOperationID: String) throws -> LocalJSONValue {
        typealias S = LocalIntervalEffectSupport
        try S.assertIntervalWorld(world); try S.assertIntervalWorld(originalMatchWorld)
        let economy = world.state["economy"]!, openingTick = try S.integer(originalMatchWorld.state["economy"]?["market_tick"],minimum:0), closingTick = try S.integer(economy["market_tick"],minimum:1)
        guard closingTick == (try S.add(openingTick,1)), S.sameInterval(world,originalMatchWorld,includeMarket:false) else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid source accounts interval.") }
        guard let ledger = economy["ledger"]?.array else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid accounts ledger.") }
        let entries = ledger.filter{$0.object != nil && $0["tick"] == .integer(Int64(closingTick))}
        guard !entries.isEmpty, entries.count <= 260 else { throw LocalIntervalComputationFailure.invalidEvidence("Incomplete accounts ledger.") }
        var balance = try S.subtract(S.integer(entries[0]["balance_minor_units"]),S.integer(entries[0]["amount_minor_units"]))
        let opening = try S.integer(.integer(Int64(balance)))
        for row in entries {
            guard let fields = row.object, Set(fields.keys) == Set(["tick","category","amount_minor_units","balance_minor_units","description"]) else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid accounts ledger row.") }
            _ = try S.text(row["category"],maximum:100); _ = try S.text(row["description"],maximum:2048)
            balance = try S.integer(.integer(Int64(S.add(balance,S.integer(row["amount_minor_units"])))))
            guard try S.integer(row["balance_minor_units"]) == balance else { throw LocalIntervalComputationFailure.invalidEvidence("Broken accounts balance chain.") }
        }
        guard try S.integer(economy["cash_minor_units"]) == balance else { throw LocalIntervalComputationFailure.invalidEvidence("Accounts cash does not match ledger.") }
        guard let transfers = economy["computer_transfers"]?.array, transfers.count <= 1000 else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid accounts transfers.") }
        for row in transfers {
            guard let fields = row.object, Set(fields.keys) == Set(["player_name","position","from_club","to_club"]) else { throw LocalIntervalComputationFailure.invalidEvidence("Invalid accounts transfer row.") }
            for value in fields.values { _ = try S.text(value,maximum:256) }
        }
        let warning: LocalJSONValue
        if S.truth(economy["overdraft_review"]?["active"]) { warning = economy["overdraft_review"]?["warning"] ?? .null }
        else if try S.integer(S.coalesce(economy["budget_review"]?["wage_overage_minor_units"],.integer(0))) > 0 { warning = economy["budget_review"]?["warning"] ?? .null }
        else { warning = .null }
        if warning != .null { _ = try S.text(warning,maximum:2048) }
        let wages = try S.integer(economy["wage_budget_minor_units"],minimum:0), payroll = try S.integer(economy["budget_review"]?["weekly_payroll_minor_units"],minimum:0)
        let variance = try S.integer(.integer(Int64(S.subtract(wages,payroll))))
        return .object(["source_match_operation_id":.string(sourceMatchOperationID),"opening_market_tick":.integer(Int64(openingTick)),"closing_market_tick":.integer(Int64(closingTick)),"opening_balance_minor_units":.integer(Int64(opening)),"closing_balance_minor_units":.integer(Int64(balance)),"entries":.array(entries),"transfer_budget_minor_units":.integer(Int64(try S.integer(economy["transfer_budget_minor_units"],minimum:0))),"wage_budget_minor_units":.integer(Int64(wages)),"weekly_payroll_minor_units":.integer(Int64(payroll)),"wage_variance_minor_units":.integer(Int64(variance)),"chairman_warning":warning,"computer_transfers":.array(transfers)])
    }
}
