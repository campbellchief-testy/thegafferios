import Foundation

/// Explicit pending academy reviews, preserving the source Living ensure and registration order.
public enum LocalAcademyDecisions {
    public enum Failure: Error, Equatable { case invalidWorld, invalidKey, noPendingTarget, trialEnded, unavailableTrialist, youthLimit, squadLimit }
    internal static func validKey(_ key: String) -> Bool {
        !key.isEmpty && key.utf8.count <= 50 && key.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || [46,95,45].contains($0) }
    }
    private static func prepared(_ world: LocalWorldState, key: String, catalogue: LocalCountryCatalogue) throws -> LocalLivingCareer {
        guard validKey(key) else { throw Failure.invalidKey }
        guard let trialists = world.state["living"]?["youth"]?["trialists"]?.array,
              let players = world.state["players"]?.array, players.allSatisfy({$0.object != nil}), let clubs = world.state["clubs"]?.array,
              let human = world.state["human_club_key"]?.integer, human >= 0 && human < clubs.count else { throw Failure.invalidWorld }
        guard let trialist = trialists.first(where:{$0["trialist_key"]?.string == key})?.object else { throw Failure.noPendingTarget }
        guard case .bool(let pending)? = trialist["review_pending"], let remaining = trialist["trial_matches_remaining"]?.integer,
              let completed = trialist["trial_matches_completed"]?.integer, remaining >= 0 && remaining <= 9_007_199_254_740_991,
              completed >= 0 && completed <= 9_007_199_254_740_991 else { throw Failure.invalidWorld }
        guard pending else { throw Failure.noPendingTarget }
        var career = LocalLivingCareer(world:world,catalogue:catalogue); try career.ensure(); return career
    }
    public static func continueTrial(world: LocalWorldState, trialistKey: String, catalogue: LocalCountryCatalogue) throws -> LocalWorldState {
        var career = try prepared(world,key:trialistKey,catalogue:catalogue), youth = career.living["youth"]!.object!, rows = youth["trialists"]!.array!
        guard let index = rows.firstIndex(where:{$0["trialist_key"]?.string == trialistKey}), rows[index]["review_pending"] == .bool(true) else { throw Failure.noPendingTarget }
        guard rows[index]["trial_matches_remaining"]!.integer! > 0 else { throw Failure.trialEnded }
        var row = rows[index].object!; row["review_pending"] = .bool(false); rows[index] = .object(row); youth["trialists"] = .array(rows); career.living["youth"] = .object(youth)
        return try career.snapshot()
    }
    public static func releaseTrial(world: LocalWorldState, trialistKey: String, catalogue: LocalCountryCatalogue) throws -> LocalWorldState {
        var career = try prepared(world,key:trialistKey,catalogue:catalogue), youth = career.living["youth"]!.object!, rows = youth["trialists"]!.array!
        guard let index = rows.firstIndex(where:{$0["trialist_key"]?.string == trialistKey}) else { throw Failure.unavailableTrialist }
        rows.remove(at:index); youth["trialists"] = .array(rows); career.living["youth"] = .object(youth)
        return try career.snapshot()
    }
    public static func signYouth(world: LocalWorldState, trialistKey: String, catalogue: LocalCountryCatalogue) throws -> LocalWorldState {
        var career = try prepared(world,key:trialistKey,catalogue:catalogue), youth = career.living["youth"]!.object!, rows = youth["trialists"]!.array!
        guard let index = rows.firstIndex(where:{$0["trialist_key"]?.string == trialistKey}), var player = rows[index].object else { throw Failure.unavailableTrialist }
        guard player["review_pending"] == .bool(true) else { throw Failure.noPendingTarget }
        guard player.matchInt("age") < 18 else { throw Failure.unavailableTrialist }
        let squad = career.players.filter { $0["club_key"]?.integer == Int64(career.human) }
        guard squad.filter({Int($0["age"]!.integer!) < 18}).count < 10 else { throw Failure.youthLimit }
        guard squad.count < 35 else { throw Failure.squadLimit }
        let key = (career.players.map { Int($0["player_key"]!.integer!) }.max().map{$0+1}) ?? 1, years = max(1,18-player.matchInt("age"))
        for field in ["trialist_key","trial_matches_remaining","trial_matches_completed","review_pending"] { player.removeValue(forKey:field) }
        player["player_key"] = .integer(Int64(key)); player["club_key"] = .integer(Int64(career.human)); player["proficiency"] = .string("Natural"); player["preferred_foot"] = .string(player.matchString("position") == "Left back" ? "Left" : "Right")
        player["potential"] = .integer(Int64(player.matchInt("potential",default:min(255,player.matchInt("ability")+35)))); player["maximum_ability"] = player["ability"]!
        player["fitness"] = .integer(230); player["form"] = .integer(128); player["confidence"] = .integer(128); player["registered"] = .bool(true); player["squad_status"] = .string("reserve"); player["assessment_seed"] = .integer(Int64(key%255))
        player["contract"] = .object(["expires_tick":.integer(Int64(try LocalContractClock.expiryAfterYears(career.snapshot(),years:years))),"weekly_wage_minor_units":.integer(25000),"promised_role":.string("Prospect"),"renewal_cooldown_until_tick":.null,"youth_contract":.bool(true)])
        player["listed"] = .bool(false); player["last_transfer_tick"] = .null
        // Source copies trial attributes before replacing assessment_seed; it does not regenerate them here.
        career.players.append(.object(player)); rows.remove(at:index); youth["trialists"] = .array(rows); career.living["youth"] = .object(youth)
        return try career.snapshot()
    }
}
