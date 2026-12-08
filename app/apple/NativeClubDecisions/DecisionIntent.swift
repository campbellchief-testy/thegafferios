import Foundation

public enum DecisionCoreFailure: Error { case invalidInput, invalidReceipt, pending, staleObservation }
public enum ClubDecisionAction: String, CaseIterable {
    case renew
    case releaseExpiredPlayer = "release-expired-player"
    case signTrialist = "sign-trialist"
    case retainTrialist = "retain-trialist"
    case releaseTrialist = "release-trialist"
    var contractAction: Bool { self == .renew || self == .releaseExpiredPlayer }
}
public struct DecisionRenewalTerms: Equatable {
    public let weeklyWageMinorUnits: Int
    public let years: Int
    public let signingFeeMinorUnits: Int
}
public struct DecisionIntent: Equatable {
    public let scope: JournalScope
    public let careerID: Int
    public let sourceMatchOperationID: String
    public let weeklyOperationID: String
    public let operationID: String
    public let expectedVersion: Int
    public let action: ClubDecisionAction
    public let playerKey: Int?
    public let trialistKey: String?
    public let terms: DecisionRenewalTerms?
    public let preimage: String
    public let digest: String
    public let submissionJSON: Data

    public init(scope: JournalScope, careerID: Int, sourceMatchOperationID: String, input: [String: Any]) throws {
        guard JournalScope.validID(careerID), JournalScope.validID(scope.accountID),
              let base = URL(string: scope.applicationBase),
              try JournalScope(applicationBase: base, accountID: scope.accountID, allowDebugLoopbackHTTP: true) == scope,
              let operation = input["operation_id"] as? String, Self.validUUID(operation), Self.validUUID(sourceMatchOperationID),
              let weekly = input["weekly_operation_id"] as? String, Self.validUUID(weekly),
              let actionString = input["action"] as? String, let action = ClubDecisionAction(rawValue: actionString) else { throw DecisionCoreFailure.invalidInput }
        let version = try MatchJSON.integer(input["expected_version"], min: 1, max: MatchJSON.max - 1)
        var fields = ["operation_id", "expected_version", "weekly_operation_id", "action"]
        var body: [String: Any] = ["operation_id": operation, "expected_version": version, "weekly_operation_id": weekly, "action": action.rawValue]
        var termValues: [Int] = []
        let target: Any
        if action.contractAction {
            fields.append("player_key")
            let key = try MatchJSON.integer(input["player_key"])
            playerKey = key; trialistKey = nil; target = key; body["player_key"] = key
            if action == .renew {
                fields += ["weekly_wage_minor_units", "years", "signing_fee_minor_units"]
                let wage = try MatchJSON.integer(input["weekly_wage_minor_units"], min: 1)
                let years = try MatchJSON.integer(input["years"], min: 1, max: 5)
                let fee = try MatchJSON.integer(input["signing_fee_minor_units"])
                terms = DecisionRenewalTerms(weeklyWageMinorUnits: wage, years: years, signingFeeMinorUnits: fee)
                termValues = [wage, years, fee]
                body["weekly_wage_minor_units"] = wage; body["years"] = years; body["signing_fee_minor_units"] = fee
            } else { terms = nil }
        } else {
            fields.append("trialist_key")
            guard let key = input["trialist_key"] as? String, key.range(of: "^[A-Za-z0-9._-]{1,50}\\z", options: .regularExpression) != nil else { throw DecisionCoreFailure.invalidInput }
            trialistKey = key; playerKey = nil; terms = nil; target = key; body["trialist_key"] = key
        }
        try MatchJSON.keys(input, fields, exact: true)
        let canonical: [Any] = ["career-club-decision", 1, scope.accountID, careerID, operation, version, sourceMatchOperationID, weekly, action.rawValue, target, termValues]
        let preimage = try MatchJSON.preimage("career-club-decision:v1", canonical)
        self.scope = scope; self.careerID = careerID; self.sourceMatchOperationID = sourceMatchOperationID
        weeklyOperationID = weekly; operationID = operation; expectedVersion = version; self.action = action
        self.preimage = preimage; digest = journalSHA256(Data(preimage.utf8))
        submissionJSON = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes])
    }
    public init(scope: JournalScope, careerID: Int, sourceMatchOperationID: String, inputJSON: Data) throws {
        guard inputJSON.count <= 8192 else { throw DecisionCoreFailure.invalidInput }
        try self.init(scope: scope, careerID: careerID, sourceMatchOperationID: sourceMatchOperationID, input: MatchJSON.parse(inputJSON))
    }
    static func validUUID(_ value: String) -> Bool {
        value.range(of: "^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\\z", options: .regularExpression) != nil
    }
}
