import Foundation

/// The actual 52-managed-match contract clock, independent of calendar week progression.
public enum LocalContractClock {
    public static let gamesPerYear = 52
    public enum Failure: Error { case malformedWorld, arithmeticOverflow }
    private static func add(_ left: Int, _ right: Int) throws -> Int {
        let (value,overflow) = left.addingReportingOverflow(right); guard !overflow else { throw Failure.arithmeticOverflow }; return value
    }
    private static func multiply(_ left: Int, _ right: Int) throws -> Int {
        let (value,overflow) = left.multipliedReportingOverflow(by:right); guard !overflow else { throw Failure.arithmeticOverflow }; return value
    }
    public static func current(_ world: LocalWorldState) -> Int { world.state["calendar"]?["contract_tick"]?.integer.map(Int.init) ?? 0 }
    public static func legacySeasonExpiryTick(season: Int, playerKey: Int) throws -> Int {
        max(0,try add(add(multiply(add(season,-1),gamesPerYear),12),playerKey%40))
    }
    public static func ensure(_ world: LocalWorldState) throws -> LocalWorldState {
        guard var state = world.state.object, let values = state["players"]?.array else { throw Failure.malformedWorld }
        var calendar = state["calendar"]?.object ?? [:]
        if calendar["contract_tick"] == nil || calendar["contract_tick"] == .null {
            let season = calendar.matchInt("season",default:1), week = calendar.matchInt("week",default:1)
            let tick = max(0,try add(multiply(add(season,-1),gamesPerYear),max(0,min(gamesPerYear-1,add(week,-1)))))
            calendar["contract_tick"] = .integer(Int64(tick))
        }
        state["calendar"] = .object(calendar)
        let tick = calendar.matchInt("contract_tick")
        var players: [LocalJSONValue] = []
        for value in values {
            guard var player = value.object else { throw Failure.malformedWorld }
            var contract = player["contract"]?.object ?? [:]
            if contract["expires_tick"] == nil || contract["expires_tick"] == .null {
                let legacy = contract.matchInt("expires_season"), key = player.matchInt("player_key")
                let expiry = legacy > 0 ? try legacySeasonExpiryTick(season:legacy,playerKey:key) : try add(tick,multiply(2+key%3,gamesPerYear))
                contract["expires_tick"] = .integer(Int64(expiry))
            }
            contract.removeValue(forKey:"expires_season"); player["contract"] = .object(contract); players.append(.object(player))
        }
        state["players"] = .array(players)
        return try LocalWorldState(state:.object(state))
    }
    @discardableResult public static func advance(_ world: inout LocalWorldState) throws -> Int {
        let ensured = try ensure(world)
        var state = ensured.state.object!, calendar = state["calendar"]!.object!
        let tick = try add(current(ensured),1); calendar["contract_tick"] = .integer(Int64(tick)); state["calendar"] = .object(calendar)
        world = try LocalWorldState(state:.object(state))
        return tick
    }
    public static func expiryAfterYears(_ world: LocalWorldState, years: Int) throws -> Int { try add(current(world),multiply(max(1,years),gamesPerYear)) }
    public static func gamesRemaining(_ world: LocalWorldState, player: LocalJSONValue) throws -> Int {
        let tick = current(world), expiry = player["contract"]?["expires_tick"]?.integer.map(Int.init) ?? tick
        let (remaining,overflow) = expiry.subtractingReportingOverflow(tick); guard !overflow else { throw Failure.arithmeticOverflow }
        return max(0,remaining)
    }
    public static func isExpired(_ world: LocalWorldState, player: LocalJSONValue) throws -> Bool { try gamesRemaining(world,player:player) == 0 }
}
