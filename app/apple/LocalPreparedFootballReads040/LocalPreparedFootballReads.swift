import Foundation

/// Endpoint-specific ephemeral copies of the actual FootballWorldController DATA computations.
internal enum LocalPreparedFootballReads {
    static func club(world:LocalWorldState)throws->LocalJSONValue {
        try LocalPublicViews.validate(world)
        return try LocalFootballViews.club(world)
    }
    static func divisions(world:LocalWorldState)throws->LocalJSONValue {
        try LocalPublicViews.validate(world)
        return try LocalFootballViews.divisions(world)
    }
    static func squad(state:LocalDomesticCupState)throws->LocalJSONValue {
        try LocalPublicViews.validate(state.world)
        let clocked=try LocalContractClock.ensure(state.world)
        let domestic=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:clocked,cupOrder:state.cupOrder))
        return try LocalFootballViews.squadWithPreparedClock(domestic.world)
    }
    static func fixtures(state:LocalEuropeanCompetitionState,cupOrder:[String])throws->LocalJSONValue {
        let prepared=try prepareCalendar(state:state,cupOrder:cupOrder)
        return try LocalCalendarViews.fixtures(prepared.european.world)
    }
    static func calendar(state:LocalEuropeanCompetitionState,cupOrder:[String])throws->LocalJSONValue {
        let prepared=try prepareCalendar(state:state,cupOrder:cupOrder)
        return try LocalCalendarViews.calendar(prepared.european.world,cupOrder:prepared.cupOrder,europeanOrder:prepared.european.competitionOrder)
    }
    /// Each endpoint starts from the SAME original input, never another endpoint's normalized copy.
    static func football(state:LocalEuropeanCompetitionState,cupOrder:[String])throws->LocalJSONValue {
        .object(["club":try club(world:state.world),"squad":try squad(state:LocalDomesticCupState(world:state.world,cupOrder:cupOrder)),"divisions":try divisions(world:state.world),"fixtures":try fixtures(state:state,cupOrder:cupOrder),"calendar":try calendar(state:state,cupOrder:cupOrder)])
    }
    // These convenience APIs interpret only canonical-reopened INPUT order, before any scheduler append.
    static func squad(world:LocalWorldState)throws->LocalJSONValue {
        try squad(state:LocalDomesticCupState.canonicalInput(world:world))
    }
    static func fixtures(world:LocalWorldState)throws->LocalJSONValue {
        try fixtures(state:canonicalEuropean(world),cupOrder:LocalDomesticCupState.canonicalInput(world:world).cupOrder)
    }
    static func calendar(world:LocalWorldState)throws->LocalJSONValue {
        try calendar(state:canonicalEuropean(world),cupOrder:LocalDomesticCupState.canonicalInput(world:world).cupOrder)
    }
    static func football(world:LocalWorldState)throws->LocalJSONValue {
        try football(state:canonicalEuropean(world),cupOrder:LocalDomesticCupState.canonicalInput(world:world).cupOrder)
    }
    private static func canonicalEuropean(_ world:LocalWorldState)throws->LocalEuropeanCompetitionState {
        let order=world.state["european_competitions"]?.object.map{LocalPublicViews.keys($0)} ?? []
        return try LocalEuropeanCompetitionState(world:world,competitionOrder:order)
    }
    private static func prepareCalendar(state:LocalEuropeanCompetitionState,cupOrder:[String])throws->(european:LocalEuropeanCompetitionState,cupOrder:[String]) {
        try LocalPublicViews.validate(state.world)
        let domestic=try LocalDomesticCupRuntime.ensureInitialDraws(state:LocalDomesticCupState(world:state.world,cupOrder:cupOrder))
        let european=try LocalEuropeanCompetitionRuntime.initialize(state:LocalEuropeanCompetitionState(world:domestic.world,competitionOrder:state.competitionOrder))
        return (european,domestic.cupOrder)
    }
}
