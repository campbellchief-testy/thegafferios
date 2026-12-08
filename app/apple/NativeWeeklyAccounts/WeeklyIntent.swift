import Foundation

public enum WeeklyCoreFailure: Error { case invalidInput, invalidReceipt, pending, staleObservation }

public struct WeeklyIntent: Equatable {
    public let scope: JournalScope
    public let careerID: Int
    public let sourceMatchOperationID: String
    public let operationID: String
    public let expectedVersion: Int
    public let preimage: String
    public let digest: String
    public let submissionJSON: Data

    public init(scope: JournalScope, careerID: Int, sourceMatchOperationID: String, input: [String: Any]) throws {
        guard JournalScope.validID(careerID), JournalScope.validID(scope.accountID),
              let base = URL(string: scope.applicationBase),
              try JournalScope(applicationBase: base, accountID: scope.accountID, allowDebugLoopbackHTTP: true) == scope else { throw WeeklyCoreFailure.invalidInput }
        try MatchJSON.keys(input, ["operation_id", "expected_version"], exact: true)
        guard let operation = input["operation_id"] as? String,
              Self.validUUID(operation), Self.validUUID(sourceMatchOperationID) else { throw WeeklyCoreFailure.invalidInput }
        let version = try MatchJSON.integer(input["expected_version"], min: 1, max: MatchJSON.max - 1)
        let canonical: [Any] = ["career-weekly-accounts", 1, scope.accountID, careerID, operation, version, sourceMatchOperationID]
        let preimage = try MatchJSON.preimage("career-weekly-accounts:v1", canonical)
        self.scope = scope; self.careerID = careerID; self.sourceMatchOperationID = sourceMatchOperationID
        operationID = operation; expectedVersion = version; self.preimage = preimage
        digest = journalSHA256(Data(preimage.utf8))
        submissionJSON = try JSONSerialization.data(withJSONObject: ["operation_id": operation, "expected_version": version], options: [.sortedKeys, .withoutEscapingSlashes])
    }
    public init(scope: JournalScope, careerID: Int, sourceMatchOperationID: String, inputJSON: Data) throws {
        guard inputJSON.count <= 8192 else { throw WeeklyCoreFailure.invalidInput }
        try self.init(scope: scope, careerID: careerID, sourceMatchOperationID: sourceMatchOperationID, input: MatchJSON.parse(inputJSON))
    }
    static func validUUID(_ value: String) -> Bool {
        value.range(of: "^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\\z", options: .regularExpression) != nil
    }
}
