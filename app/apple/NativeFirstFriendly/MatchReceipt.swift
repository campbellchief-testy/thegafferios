import Foundation

public struct MatchEffect: Equatable {
    public let fixtureIndex: Int
    public let fixtureDate: String
    public let competition: String
    public let competitionRound: Int
    public let homeClubKey: Int
    public let awayClubKey: Int
    public let homeClub: String
    public let awayClub: String
    public let homeGoals: Int
    public let awayGoals: Int
    public let penalties: MatchPenalties?
    public let finalSeed: Int
    public let actionCount: Int
    public let actionIDsSHA256: String
    public let reportIdentitySHA256: String
    public var reportVersion: Int { 2 }
    public var engineVersion: String { "spatial_v1" }
    public var reportPreimage: String {
        // Every component was validated on construction.
        try! MatchJSON.preimage("career-match-report:v1", [2, fixtureIndex, fixtureDate, competition, competitionRound, homeClubKey, awayClubKey, homeClub, awayClub, homeGoals, awayGoals, penalties.map { [$0.home, $0.away, $0.winner] as [Any] } as Any? ?? NSNull(), engineVersion, finalSeed, actionCount, actionIDsSHA256])
    }
    public init(object: [String: Any]) throws {
        try MatchJSON.keys(object, ["fixture_index", "fixture_date", "competition", "competition_round", "home_club_key", "away_club_key", "home_club", "away_club", "home_goals", "away_goals", "penalties", "engine_version", "final_seed", "report_version", "action_count", "action_ids_sha256", "report_identity_sha256"], exact: true)
        guard try MatchJSON.integer(object["report_version"]) == 2, object["engine_version"] as? String == "spatial_v1" else { throw MatchCoreFailure.invalidReceipt }
        fixtureIndex = try MatchJSON.integer(object["fixture_index"], min: -4)
        fixtureDate = try Self.text(object["fixture_date"])
        guard Self.validDate(fixtureDate) else { throw MatchCoreFailure.invalidReceipt }
        competition = try Self.text(object["competition"]); competitionRound = try MatchJSON.integer(object["competition_round"])
        homeClubKey = try MatchJSON.integer(object["home_club_key"]); awayClubKey = try MatchJSON.integer(object["away_club_key"])
        guard homeClubKey != awayClubKey else { throw MatchCoreFailure.invalidReceipt }
        homeClub = try Self.text(object["home_club"]); awayClub = try Self.text(object["away_club"])
        homeGoals = try MatchJSON.integer(object["home_goals"]); awayGoals = try MatchJSON.integer(object["away_goals"])
        if object["penalties"] is NSNull { penalties = nil }
        else {
            guard let p = object["penalties"] as? [String: Any] else { throw MatchCoreFailure.invalidReceipt }
            try MatchJSON.keys(p, ["home", "away", "winner"], exact: true)
            let h = try MatchJSON.integer(p["home"]), a = try MatchJSON.integer(p["away"])
            guard h != a, p["winner"] as? String == (h > a ? "home" : "away") else { throw MatchCoreFailure.invalidReceipt }
            penalties = MatchPenalties(home: h, away: a, winner: h > a ? "home" : "away")
        }
        finalSeed = try MatchJSON.integer(object["final_seed"], max: 65535)
        actionCount = try MatchJSON.integer(object["action_count"])
        actionIDsSHA256 = try Self.hash(object["action_ids_sha256"]); reportIdentitySHA256 = try Self.hash(object["report_identity_sha256"])
        guard journalSHA256(Data(reportPreimage.utf8)) == reportIdentitySHA256 else { throw MatchCoreFailure.invalidReceipt }
    }
    public func validateActionIDs(_ ordered: [String]) throws {
        guard ordered.count == actionCount, ordered.enumerated().allSatisfy({ $0.element == String(format: "A%03d", $0.offset + 1) }),
              try journalSHA256(Data(MatchJSON.preimage("career-match-actions:v1", ordered).utf8)) == actionIDsSHA256 else { throw MatchCoreFailure.invalidReceipt }
    }
    static func hash(_ value: Any?) throws -> String {
        guard let s = value as? String, s.range(of: "^[0-9a-f]{64}\\z", options: .regularExpression) != nil else { throw MatchCoreFailure.invalidReceipt }; return s
    }
    static func text(_ value: Any?) throws -> String {
        guard let s = value as? String, !s.isEmpty, s.utf8.count <= 4096 else { throw MatchCoreFailure.invalidReceipt }; return s
    }
    static func validDate(_ s: String) -> Bool {
        guard s.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}\\z", options: .regularExpression) != nil, !s.hasPrefix("0000") else { return false }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.timeZone = TimeZone(secondsFromGMT: 0); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        return f.date(from: s).map { f.string(from: $0) == s } ?? false
    }
}
public struct MatchPenalties: Equatable { public let home: Int; public let away: Int; public let winner: String }
public struct MatchReceipt: Equatable {
    public let completed: Bool
    public let effect: MatchEffect?
    public let completedAt: String?
    public let rawJSON: Data
    public init(data: Data, matching intent: MatchIntent) throws {
        guard data.count <= 65536 else { throw MatchCoreFailure.invalidReceipt }
        let o = try MatchJSON.parse(data)
        try MatchJSON.keys(o, ["schema_version", "family", "account_id", "career_id", "operation_id", "intent_sha256", "expected_version", "result_version", "status", "effect", "completed_at"], exact: true)
        guard try MatchJSON.integer(o["schema_version"]) == 1, o["family"] as? String == "career-match",
              try MatchJSON.integer(o["account_id"], min: 1) == intent.scope.accountID,
              try MatchJSON.integer(o["career_id"], min: 1) == intent.careerID,
              o["operation_id"] as? String == intent.operationID else { throw MatchCoreFailure.invalidReceipt }
        let status = try MatchJSON.choice(o["status"], ["completed", "not_observed"])
        completed = status == "completed"
        if completed {
            guard o["intent_sha256"] as? String == intent.digest,
                  try MatchJSON.integer(o["expected_version"], min: 1) == intent.expectedVersion,
                  intent.expectedVersion < MatchJSON.max,
                  try MatchJSON.integer(o["result_version"], min: 1) == intent.expectedVersion + 1,
                  let object = o["effect"] as? [String: Any], let time = o["completed_at"] as? String,
                  Self.validTime(time) else { throw MatchCoreFailure.invalidReceipt }
            let effect = try MatchEffect(object: object)
            guard let round=MatchIntent.supportedFriendlyRound(intent.fixtureIndex),effect.fixtureIndex == intent.fixtureIndex,effect.competitionRound == round else { throw MatchCoreFailure.invalidReceipt }
            self.effect = effect; completedAt = time
        } else {
            guard ["intent_sha256", "expected_version", "result_version", "effect", "completed_at"].allSatisfy({ o[$0] is NSNull }) else { throw MatchCoreFailure.invalidReceipt }
            effect = nil; completedAt = nil
        }
        rawJSON = data
    }
    static func validTime(_ s: String) -> Bool {
        guard s.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\\.[0-9]{6}Z\\z", options: .regularExpression) != nil,
              MatchEffect.validDate(String(s.prefix(10))) else { return false }
        let parts = s.dropFirst(11).prefix(8).split(separator: ":").compactMap { Int($0) }
        return parts.count == 3 && parts[0] < 24 && parts[1] < 60 && parts[2] < 60
    }
}
