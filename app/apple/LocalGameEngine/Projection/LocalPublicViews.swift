import Foundation

/// Local projections of the existing public DATA models. Never persists view normalization.
public enum LocalPublicViews {
    public enum Failure: Error { case malformedWorld, unpreparedCompetition, invalidDate, missingPlayer }
    public static func football(world: LocalWorldState, catalogue: LocalCountryCatalogue) throws -> LocalJSONValue {
        try validate(world)
        return .object(["club":try LocalFootballViews.club(world),"squad":try LocalFootballViews.squad(world),"divisions":try LocalFootballViews.divisions(world),"fixtures":try LocalCalendarViews.fixtures(world),"calendar":try LocalCalendarViews.calendar(world)])
    }
    public static func economy(world: LocalWorldState) throws -> LocalJSONValue { try validate(world); return try LocalEconomyViews.project(world) }
    public static func living(world: LocalWorldState, catalogue: LocalCountryCatalogue) throws -> LocalJSONValue { try validate(world); var copy = LocalLivingCareer(world:world,catalogue:catalogue); try copy.ensure(); return try LocalLivingViews.project(copy.snapshot(),catalogue:catalogue) }
    static func validate(_ world: LocalWorldState) throws {
        guard let root = world.state.object, let clubs = root["clubs"]?.array, let players = root["players"]?.array,
              let key = root["human_club_key"]?.integer, key >= 0, key < clubs.count,
              clubs.allSatisfy({$0.object != nil}), players.allSatisfy({$0.object != nil}), root["calendar"]?.object != nil, root["fixtures"]?.array != nil, root["divisions"]?.array != nil, root["tables"] != nil else { throw Failure.malformedWorld }
    }
    // Source snapshots canonicalize object keys before saving. PHP array_values on decoded maps follows this order.
    static func values(_ value: LocalJSONValue?) -> [LocalJSONValue] { if let a = value?.array { return a }; if let d = value?.object { return d.keys.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)}.map{d[$0]!} }; return [] }
    static func keys(_ object: [String:LocalJSONValue]) -> [String] { object.keys.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)} }
    static func history(_ value: LocalJSONValue?) -> [LocalJSONValue] { values(value).filter{$0.object != nil || $0.array != nil} }
}
