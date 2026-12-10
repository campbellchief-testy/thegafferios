import Foundation

public enum LocalLiveMatchCommand {
    case setFormation(minute: Int, formation: String, lineup: [Int], tactics: [String:String]?)
    case substitution(minute: Int, formation: String, lineup: [Int], outgoing: Int, incoming: Int, tactics: [String:String]?)
}
public struct LocalLiveMatchManagementResult {
    public let state: LocalPlayerDevelopmentPlanState
    /// Source public response computation without a fabricated persistence version.
    public let presentation: LocalJSONValue
}

/// General raw-order result. Chained raw calls must carry this order rather than infer map iteration.
public struct LocalOrderedLiveMatchManagementResult {
    public let state:LocalPlayerDevelopmentPlanState
    public let presentation:LocalJSONValue
    public let engineNameOrder:[String]
}

/// Pure stored-report management: no resimulation, clock progression or persistence admission.
public enum LocalLiveMatchManagement {
    public enum Failure: Error, Equatable { case invalidRequest, malformedWorld, unsupportedShape, arithmeticOverflow, business(String) }
    /// Legacy convenience: preserves its existing fail-closed behavior when raw object order is unavailable.
    public static func update(state input: LocalPlayerDevelopmentPlanState, fixtureIndex: Int, command: LocalLiveMatchCommand) throws -> LocalLiveMatchManagementResult {
        try updateImpl(state:input,engineNameOrder:nil,fixtureIndex:fixtureIndex,command:command).result
    }
    /// General value API: explicit actual PHP key order, independent of Swift Dictionary traversal.
    public static func update(state input:LocalPlayerDevelopmentPlanState,engineNameOrder:[String],fixtureIndex:Int,command:LocalLiveMatchCommand)throws->LocalOrderedLiveMatchManagementResult {
        let updated=try updateImpl(state:input,engineNameOrder:engineNameOrder,fixtureIndex:fixtureIndex,command:command)
        guard let order=updated.order else{throw Failure.unsupportedShape}
        return LocalOrderedLiveMatchManagementResult(state:updated.result.state,presentation:updated.result.presentation,engineNameOrder:order)
    }
    private static func updateImpl(state input:LocalPlayerDevelopmentPlanState,engineNameOrder:[String]?,fixtureIndex:Int,command:LocalLiveMatchCommand)throws->(result:LocalLiveMatchManagementResult,order:[String]?) {
        typealias S = LocalLiveMatchManagementSupport
        let minute: Int, formation: String, lineup: [Int], suppliedTactics: [String:String]?, outgoing: Int?, incoming: Int?, operation: String
        switch command {
        case let .setFormation(m,f,l,t): minute = m; formation = f; lineup = l; suppliedTactics = t; outgoing = nil; incoming = nil; operation = "set-formation"
        case let .substitution(m,f,l,o,i,t): minute = m; formation = f; lineup = l; suppliedTactics = t; outgoing = o; incoming = i; operation = "substitution"
        }
        try S.admit(fixtureIndex:fixtureIndex,minute:minute,formation:formation,lineup:lineup,outgoing:outgoing,incoming:incoming,tactics:suppliedTactics)
        var report = try S.report(input.world,fixtureIndex:fixtureIndex)
        guard var management = report["live_management"]?.object else {
            if report["live_management"]?.array != nil { throw Failure.unsupportedShape }
            throw Failure.business("This match does not have an active managed-team state.")
        }
        var aliasOrder=engineNameOrder
        if let aliasOrder{try S.validateAliasOrder(management["engine_names"],order:aliasOrder)}
        let players = try S.players(input.world)
        try S.assertManagedLineup(world:input.world,players:players,lineup:lineup,formation:formation)
        var state = input
        if let outgoing, let incoming {
            try S.substitute(&management,lineup:lineup,outgoing:outgoing,incoming:incoming,engineNameOrder:&aliasOrder)
            // The source helper owns negative-fixture behavior; do not skip it for friendlies here.
            let season = try S.integer(management["season"] == nil || management["season"] == .null ? input.world.state["calendar"]?["season"] : management["season"])
            state = try LocalPlayerDevelopmentPlans.recordSubstitution(state:state,fixtureIndex:fixtureIndex,season:season,minute:minute,duration:S.truth(report["extra_time"]) ? 120:90,outgoing:outgoing,incoming:incoming)
        } else { try S.assertSamePlayers(try S.lineup(management["lineup"]),lineup) }
        let tactics = try LocalTeamTactics.normalize(suppliedTactics ?? S.tactics(management["tactics"]))
        management["formation"] = .string(formation); management["lineup"] = .array(lineup.map{.integer(Int64($0))}); management["tactics"] = .object(tactics.mapValues(LocalJSONValue.string))
        var adjustments = try S.adjustments(management["adjustments"])
        var adjustment: [String:LocalJSONValue] = ["operation":.string(operation),"minute":.integer(Int64(minute)),"formation":.string(formation),"lineup":management["lineup"]!]
        if let outgoing { adjustment["outgoing_player_key"] = .integer(Int64(outgoing)) }
        if let incoming { adjustment["incoming_player_key"] = .integer(Int64(incoming)) }
        adjustments.append(.object(adjustment)); management["adjustments"] = .array(Array(adjustments.suffix(20)))
        report["live_management"] = .object(management)
        let world = try S.putReport(state.world,fixtureIndex:fixtureIndex,report:.object(report))
        state = try LocalPlayerDevelopmentPlanState(world:world,planOrder:state.planOrder)
        let publicLineup = try S.publicLineup(players:players,management:management,lineup:lineup,formation:formation,tactics:tactics)
        let presentation: LocalJSONValue = .object(["fixture_index":.integer(Int64(fixtureIndex)),"formation":.string(formation),"tactics":management["tactics"]!,"substitutions_used":.integer(Int64(try S.integer(management["substitutions_used"]))),"lineup":.array(publicLineup)])
        return (LocalLiveMatchManagementResult(state:state,presentation:presentation),aliasOrder)
    }
}
