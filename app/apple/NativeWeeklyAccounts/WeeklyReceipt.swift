import Foundation

public struct WeeklyLedgerEntry: Equatable {
    public let tick: Int
    public let category: String
    public let amountMinorUnits: Int
    public let balanceMinorUnits: Int
    public let description: String
}
public struct WeeklyComputerTransfer: Equatable {
    public let playerName: String
    public let position: String
    public let fromClub: String
    public let toClub: String
}
public struct WeeklyEffect: Equatable {
    public let sourceMatchOperationID: String
    public let openingMarketTick: Int
    public let closingMarketTick: Int
    public let openingBalanceMinorUnits: Int
    public let closingBalanceMinorUnits: Int
    public let entries: [WeeklyLedgerEntry]
    public let transferBudgetMinorUnits: Int
    public let wageBudgetMinorUnits: Int
    public let weeklyPayrollMinorUnits: Int
    public let wageVarianceMinorUnits: Int
    public let chairmanWarning: String?
    public let computerTransfers: [WeeklyComputerTransfer]

    public init(object: [String: Any], matching intent: WeeklyIntent) throws {
        try MatchJSON.keys(object, ["source_match_operation_id", "opening_market_tick", "closing_market_tick", "opening_balance_minor_units", "closing_balance_minor_units", "entries", "transfer_budget_minor_units", "wage_budget_minor_units", "weekly_payroll_minor_units", "wage_variance_minor_units", "chairman_warning", "computer_transfers"], exact: true)
        guard object["source_match_operation_id"] as? String == intent.sourceMatchOperationID else { throw WeeklyCoreFailure.invalidReceipt }
        sourceMatchOperationID = intent.sourceMatchOperationID
        openingMarketTick = try MatchJSON.integer(object["opening_market_tick"], max: MatchJSON.max - 1)
        closingMarketTick = try MatchJSON.integer(object["closing_market_tick"], min: 1)
        guard closingMarketTick == openingMarketTick + 1 else { throw WeeklyCoreFailure.invalidReceipt }
        openingBalanceMinorUnits = try MatchJSON.integer(object["opening_balance_minor_units"], min: -MatchJSON.max)
        closingBalanceMinorUnits = try MatchJSON.integer(object["closing_balance_minor_units"], min: -MatchJSON.max)
        let rows = try MatchJSON.array(object["entries"])
        guard (1...260).contains(rows.count) else { throw WeeklyCoreFailure.invalidReceipt }
        var entries: [WeeklyLedgerEntry] = [], balance = openingBalanceMinorUnits
        for row in rows {
            guard let row = row as? [String: Any] else { throw WeeklyCoreFailure.invalidReceipt }
            try MatchJSON.keys(row, ["tick", "category", "amount_minor_units", "balance_minor_units", "description"], exact: true)
            let tick = try MatchJSON.integer(row["tick"], min: 1)
            guard tick == closingMarketTick else { throw WeeklyCoreFailure.invalidReceipt }
            let amount = try MatchJSON.integer(row["amount_minor_units"], min: -MatchJSON.max)
            let result = try MatchJSON.integer(row["balance_minor_units"], min: -MatchJSON.max)
            let sum = balance.addingReportingOverflow(amount)
            guard !sum.overflow, (-MatchJSON.max...MatchJSON.max).contains(sum.partialValue), sum.partialValue == result else { throw WeeklyCoreFailure.invalidReceipt }
            balance = result
            entries.append(WeeklyLedgerEntry(tick: tick, category: try Self.text(row["category"], bytes: 100), amountMinorUnits: amount, balanceMinorUnits: result, description: try Self.text(row["description"], bytes: 2048)))
        }
        guard balance == closingBalanceMinorUnits else { throw WeeklyCoreFailure.invalidReceipt }
        self.entries = entries
        transferBudgetMinorUnits = try MatchJSON.integer(object["transfer_budget_minor_units"])
        wageBudgetMinorUnits = try MatchJSON.integer(object["wage_budget_minor_units"])
        weeklyPayrollMinorUnits = try MatchJSON.integer(object["weekly_payroll_minor_units"])
        wageVarianceMinorUnits = try MatchJSON.integer(object["wage_variance_minor_units"], min: -MatchJSON.max)
        guard wageVarianceMinorUnits == wageBudgetMinorUnits - weeklyPayrollMinorUnits else { throw WeeklyCoreFailure.invalidReceipt }
        chairmanWarning = object["chairman_warning"] is NSNull ? nil : try Self.text(object["chairman_warning"], bytes: 2048)
        let transfers = try MatchJSON.array(object["computer_transfers"])
        guard transfers.count <= 1000 else { throw WeeklyCoreFailure.invalidReceipt }
        computerTransfers = try transfers.map { value in
            guard let row = value as? [String: Any] else { throw WeeklyCoreFailure.invalidReceipt }
            try MatchJSON.keys(row, ["player_name", "position", "from_club", "to_club"], exact: true)
            return WeeklyComputerTransfer(playerName: try Self.text(row["player_name"], bytes: 256), position: try Self.text(row["position"], bytes: 256), fromClub: try Self.text(row["from_club"], bytes: 256), toClub: try Self.text(row["to_club"], bytes: 256))
        }
    }
    static func text(_ value: Any?, bytes: Int) throws -> String {
        guard let s = value as? String, !s.isEmpty, s.utf8.count <= bytes else { throw WeeklyCoreFailure.invalidReceipt }; return s
    }
}
public struct WeeklyReceipt: Equatable {
    public let completed: Bool
    public let effect: WeeklyEffect?
    public let completedAt: String?
    public let rawJSON: Data

    public init(data: Data, matching intent: WeeklyIntent) throws {
        // The contract permits 260 ledger descriptions and 1000 four-string transfer rows, even fully escaped.
        guard data.count <= 16 * 1024 * 1024 else { throw WeeklyCoreFailure.invalidReceipt }
        let o = try MatchJSON.parse(data)
        try MatchJSON.keys(o, ["schema_version", "family", "account_id", "career_id", "operation_id", "intent_sha256", "expected_version", "result_version", "status", "effect", "completed_at"], exact: true)
        guard try MatchJSON.integer(o["schema_version"]) == 1, o["family"] as? String == "career-weekly-accounts",
              try MatchJSON.integer(o["account_id"], min: 1) == intent.scope.accountID,
              try MatchJSON.integer(o["career_id"], min: 1) == intent.careerID,
              o["operation_id"] as? String == intent.operationID else { throw WeeklyCoreFailure.invalidReceipt }
        let status = try MatchJSON.choice(o["status"], ["completed", "not_observed"])
        completed = status == "completed"
        if completed {
            guard o["intent_sha256"] as? String == intent.digest,
                  try MatchJSON.integer(o["expected_version"], min: 1, max: MatchJSON.max - 1) == intent.expectedVersion,
                  try MatchJSON.integer(o["result_version"], min: 2) == intent.expectedVersion + 1,
                  let fields = o["effect"] as? [String: Any], let timestamp = o["completed_at"] as? String,
                  MatchReceipt.validTime(timestamp) else { throw WeeklyCoreFailure.invalidReceipt }
            effect = try WeeklyEffect(object: fields, matching: intent); completedAt = timestamp
        } else {
            guard ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"].allSatisfy({ o[$0] is NSNull }) else { throw WeeklyCoreFailure.invalidReceipt }
            effect = nil; completedAt = nil
        }
        rawJSON = data
    }
}
