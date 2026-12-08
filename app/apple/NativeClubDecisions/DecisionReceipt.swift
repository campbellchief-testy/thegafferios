import Foundation
import CoreFoundation

public struct DecisionContract: Equatable {
    public let weeklyWageMinorUnits: Int
    public let expiresTick: Int
    public let renewalStatus: String
    public let renewalAttempts: Int
    public let youthContract: Bool
    init(_ o: [String: Any]) throws {
        try MatchJSON.keys(o, ["weekly_wage_minor_units", "expires_tick", "renewal_status", "renewal_attempts", "youth_contract"], exact: true)
        weeklyWageMinorUnits = try MatchJSON.integer(o["weekly_wage_minor_units"])
        expiresTick = try MatchJSON.integer(o["expires_tick"])
        renewalStatus = try MatchJSON.choice(o["renewal_status"], ["agreed", "rejected"])
        renewalAttempts = try MatchJSON.integer(o["renewal_attempts"], max: 3)
        youthContract = try DecisionWire.boolean(o["youth_contract"])
    }
}
public struct DecisionContractOutcome: Equatable {
    public let status: String
    public let attempts: Int
    public let attemptsRemaining: Int
    public let minimumWeeklyWageMinorUnits: Int?
    public let minimumSigningFeeMinorUnits: Int?
    public let agreedWeeklyWageMinorUnits: Int?
    public let agreedContractYears: Int?
    public let agreedContractGames: Int?
    public let message: String
    public let playerName: String
    init(_ o: [String: Any]) throws {
        try MatchJSON.keys(o, ["status", "attempts", "attempts_remaining", "minimum_weekly_wage_minor_units", "minimum_signing_fee_minor_units", "agreed_weekly_wage_minor_units", "agreed_contract_years", "agreed_contract_games", "message", "player_name"], exact: true)
        status = try MatchJSON.choice(o["status"], ["agreed", "rejected", "failed", "released"])
        attempts = try MatchJSON.integer(o["attempts"], max: 3)
        attemptsRemaining = try MatchJSON.integer(o["attempts_remaining"], max: 3)
        minimumWeeklyWageMinorUnits = try DecisionWire.optionalInteger(o["minimum_weekly_wage_minor_units"])
        minimumSigningFeeMinorUnits = try DecisionWire.optionalInteger(o["minimum_signing_fee_minor_units"])
        agreedWeeklyWageMinorUnits = try DecisionWire.optionalInteger(o["agreed_weekly_wage_minor_units"])
        agreedContractYears = try DecisionWire.optionalInteger(o["agreed_contract_years"], min: 1, max: 5)
        agreedContractGames = try DecisionWire.optionalInteger(o["agreed_contract_games"])
        message = try DecisionWire.text(o["message"], bytes: 2048)
        playerName = try DecisionWire.text(o["player_name"], bytes: 256)
    }
}
public struct DecisionTrialist: Equatable {
    public let trialMatchesRemaining: Int
    public let trialMatchesCompleted: Int
    public let reviewPending: Bool
    init(_ o: [String: Any]) throws {
        try MatchJSON.keys(o, ["trial_matches_remaining", "trial_matches_completed", "review_pending"], exact: true)
        trialMatchesRemaining = try MatchJSON.integer(o["trial_matches_remaining"], min: 1)
        trialMatchesCompleted = try MatchJSON.integer(o["trial_matches_completed"])
        reviewPending = try DecisionWire.boolean(o["review_pending"])
        guard !reviewPending else { throw DecisionCoreFailure.invalidReceipt }
    }
}
public struct DecisionFeeEntry: Equatable {
    public let tick: Int
    public let category: String
    public let amountMinorUnits: Int
    public let balanceMinorUnits: Int
    public let description: String
}
private enum DecisionWire {
    static func boolean(_ value: Any?) throws -> Bool {
        guard let n = value as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { throw DecisionCoreFailure.invalidReceipt }; return n.boolValue
    }
    static func optionalInteger(_ value: Any?, min: Int = 0, max: Int = MatchJSON.max) throws -> Int? {
        if value is NSNull { return nil }; return try MatchJSON.integer(value, min: min, max: max)
    }
    static func text(_ value: Any?, bytes: Int) throws -> String {
        guard let s = value as? String, !s.isEmpty, s.utf8.count <= bytes else { throw DecisionCoreFailure.invalidReceipt }; return s
    }
}
public struct DecisionEffect: Equatable {
    public let sourceMatchOperationID: String
    public let weeklyOperationID: String
    public let action: ClubDecisionAction
    public let cashBeforeMinorUnits: Int
    public let cashAfterMinorUnits: Int
    public let ledgerEntries: [DecisionFeeEntry]
    public let expiredContractCount: Int
    public let pendingAcademyReviewCount: Int
    public let playerKey: Int?
    public let playerPresent: Bool?
    public let contract: DecisionContract?
    public let contractOutcome: DecisionContractOutcome?
    public let trialistKey: String?
    public let trialistPresent: Bool?
    public let trialist: DecisionTrialist?
    public let newPlayerKey: Int?
    public let academyOutcome: String?

    public init(object o: [String: Any], matching intent: DecisionIntent) throws {
        let contractFields = ["player_key", "player_present", "contract", "contract_outcome"]
        let academyFields = ["trialist_key", "trialist_present", "trialist", "new_player_key", "academy_outcome"]
        try MatchJSON.keys(o, ["source_match_operation_id", "weekly_operation_id", "action", "cash_before_minor_units", "cash_after_minor_units", "ledger_entries", "expired_contract_count", "pending_academy_review_count"] + contractFields + academyFields, exact: true)
        guard o["source_match_operation_id"] as? String == intent.sourceMatchOperationID,
              o["weekly_operation_id"] as? String == intent.weeklyOperationID,
              o["action"] as? String == intent.action.rawValue else { throw DecisionCoreFailure.invalidReceipt }
        sourceMatchOperationID = intent.sourceMatchOperationID; weeklyOperationID = intent.weeklyOperationID; action = intent.action
        cashBeforeMinorUnits = try MatchJSON.integer(o["cash_before_minor_units"], min: -MatchJSON.max)
        cashAfterMinorUnits = try MatchJSON.integer(o["cash_after_minor_units"], min: -MatchJSON.max)
        expiredContractCount = try MatchJSON.integer(o["expired_contract_count"])
        pendingAcademyReviewCount = try MatchJSON.integer(o["pending_academy_review_count"])
        var fee = 0
        if action.contractAction {
            guard academyFields.allSatisfy({ o[$0] is NSNull }),
                  let outcomeObject = o["contract_outcome"] as? [String: Any] else { throw DecisionCoreFailure.invalidReceipt }
            let key = try MatchJSON.integer(o["player_key"])
            guard key == intent.playerKey else { throw DecisionCoreFailure.invalidReceipt }
            let present = try DecisionWire.boolean(o["player_present"])
            let outcome = try DecisionContractOutcome(outcomeObject)
            let contract: DecisionContract?
            if o["contract"] is NSNull { contract = nil }
            else {
                guard let c = o["contract"] as? [String: Any] else { throw DecisionCoreFailure.invalidReceipt }
                contract = try DecisionContract(c)
            }
            if action == .renew {
                guard let terms = intent.terms, (1...3).contains(outcome.attempts) else { throw DecisionCoreFailure.invalidReceipt }
                switch outcome.status {
                case "agreed":
                    guard present, let contract, contract.renewalStatus == "agreed", contract.renewalAttempts == 0,
                          outcome.attemptsRemaining == 0, contract.weeklyWageMinorUnits == terms.weeklyWageMinorUnits,
                          outcome.agreedWeeklyWageMinorUnits == terms.weeklyWageMinorUnits,
                          outcome.agreedContractYears == terms.years, outcome.agreedContractGames == terms.years * 52 else { throw DecisionCoreFailure.invalidReceipt }
                    fee = terms.signingFeeMinorUnits
                case "rejected":
                    guard present, let contract, contract.renewalStatus == "rejected", outcome.attempts < 3,
                          contract.renewalAttempts == outcome.attempts, outcome.attemptsRemaining == 3 - outcome.attempts else { throw DecisionCoreFailure.invalidReceipt }
                case "failed":
                    guard !present, contract == nil, outcome.attempts == 3, outcome.attemptsRemaining == 0 else { throw DecisionCoreFailure.invalidReceipt }
                default: throw DecisionCoreFailure.invalidReceipt
                }
            } else {
                guard outcome.status == "released", !present, contract == nil, outcome.attemptsRemaining == 0 else { throw DecisionCoreFailure.invalidReceipt }
            }
            if outcome.status != "agreed" {
                guard outcome.agreedWeeklyWageMinorUnits == nil, outcome.agreedContractYears == nil, outcome.agreedContractGames == nil else { throw DecisionCoreFailure.invalidReceipt }
            }
            self.playerKey = key; playerPresent = present; self.contract = contract; contractOutcome = outcome
            trialistKey = nil; trialistPresent = nil; trialist = nil; newPlayerKey = nil; academyOutcome = nil
        } else {
            guard contractFields.allSatisfy({ o[$0] is NSNull }), o["trialist_key"] as? String == intent.trialistKey else { throw DecisionCoreFailure.invalidReceipt }
            let present = try DecisionWire.boolean(o["trialist_present"])
            let newKey = try DecisionWire.optionalInteger(o["new_player_key"])
            let outcome = try MatchJSON.choice(o["academy_outcome"], ["signed", "retained", "released"])
            let trialist: DecisionTrialist?
            switch action {
            case .signTrialist:
                guard outcome == "signed", !present, o["trialist"] is NSNull, newKey != nil else { throw DecisionCoreFailure.invalidReceipt }; trialist = nil
            case .retainTrialist:
                guard outcome == "retained", present, newKey == nil, let t = o["trialist"] as? [String: Any] else { throw DecisionCoreFailure.invalidReceipt }; trialist = try DecisionTrialist(t)
            case .releaseTrialist:
                guard outcome == "released", !present, o["trialist"] is NSNull, newKey == nil else { throw DecisionCoreFailure.invalidReceipt }; trialist = nil
            default: throw DecisionCoreFailure.invalidReceipt
            }
            playerKey = nil; playerPresent = nil; contract = nil; contractOutcome = nil
            trialistKey = intent.trialistKey; trialistPresent = present; self.trialist = trialist; newPlayerKey = newKey; academyOutcome = outcome
        }
        let rows = try MatchJSON.array(o["ledger_entries"])
        if fee == 0 {
            guard rows.isEmpty, cashBeforeMinorUnits == cashAfterMinorUnits else { throw DecisionCoreFailure.invalidReceipt }
            ledgerEntries = []
        } else {
            guard rows.count == 1, let row = rows[0] as? [String: Any] else { throw DecisionCoreFailure.invalidReceipt }
            try MatchJSON.keys(row, ["tick", "category", "amount_minor_units", "balance_minor_units", "description"], exact: true)
            let tick = try MatchJSON.integer(row["tick"])
            let amount = try MatchJSON.integer(row["amount_minor_units"], min: -MatchJSON.max)
            let balance = try MatchJSON.integer(row["balance_minor_units"], min: -MatchJSON.max)
            let sum = cashBeforeMinorUnits.subtractingReportingOverflow(fee)
            guard !sum.overflow, (-MatchJSON.max...MatchJSON.max).contains(sum.partialValue), sum.partialValue == cashAfterMinorUnits,
                  amount == -fee, balance == cashAfterMinorUnits, row["category"] as? String == "signing-on-fee" else { throw DecisionCoreFailure.invalidReceipt }
            ledgerEntries = [DecisionFeeEntry(tick: tick, category: "signing-on-fee", amountMinorUnits: amount, balanceMinorUnits: balance, description: try DecisionWire.text(row["description"], bytes: 2048))]
        }
    }
}
public struct DecisionReceipt: Equatable {
    public let completed: Bool
    public let effect: DecisionEffect?
    public let completedAt: String?
    public let rawJSON: Data
    public init(data: Data, matching intent: DecisionIntent) throws {
        guard data.count <= 65536 else { throw DecisionCoreFailure.invalidReceipt }
        let o = try MatchJSON.parse(data)
        try MatchJSON.keys(o, ["schema_version", "family", "account_id", "career_id", "operation_id", "intent_sha256", "expected_version", "result_version", "status", "effect", "completed_at"], exact: true)
        guard try MatchJSON.integer(o["schema_version"]) == 1, o["family"] as? String == "career-club-decision",
              try MatchJSON.integer(o["account_id"], min: 1) == intent.scope.accountID,
              try MatchJSON.integer(o["career_id"], min: 1) == intent.careerID,
              o["operation_id"] as? String == intent.operationID else { throw DecisionCoreFailure.invalidReceipt }
        let status = try MatchJSON.choice(o["status"], ["completed", "not_observed"])
        completed = status == "completed"
        if completed {
            guard o["intent_sha256"] as? String == intent.digest,
                  try MatchJSON.integer(o["expected_version"], min: 1, max: MatchJSON.max - 1) == intent.expectedVersion,
                  try MatchJSON.integer(o["result_version"], min: 2) == intent.expectedVersion + 1,
                  let fields = o["effect"] as? [String: Any], let time = o["completed_at"] as? String,
                  MatchReceipt.validTime(time) else { throw DecisionCoreFailure.invalidReceipt }
            effect = try DecisionEffect(object: fields, matching: intent); completedAt = time
        } else {
            guard ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"].allSatisfy({ o[$0] is NSNull }) else { throw DecisionCoreFailure.invalidReceipt }
            effect = nil; completedAt = nil
        }
        rawJSON = data
    }
}
