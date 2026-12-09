import Foundation

/// Distinct source CompleteSeasonService computation. Does not run annual Living or rollover.
public enum LocalCompleteSeasonComputation {
    public struct Result {public let state:LocalEuropeanCompetitionState;public let cupOrder:[String];public let summary:LocalJSONValue;public let gameWeek:Int}
    public static func complete(state input:LocalEuropeanCompetitionState,cupOrder:[String],careerSeason:Int)throws->Result {
        guard cupOrder.count==Set(cupOrder).count,Set(cupOrder)==(try M032.cupNames(input.world)) else{throw LocalManagedMatchComputation.Failure.invalidCupOrder}
        if input.world.state["calendar"]?["stage"] != .string("season-complete-v2"){try M032.requireDomesticOrder(input.world,cupOrder)}
        let state=try LocalSeasonRuntime.complete(state:input),w=state.world.state
        func name(_ key:LocalJSONValue?)throws->LocalJSONValue{let club=try M032.club(state.world,M032.int(key));guard let name=club["name"]?.string else{throw LocalManagedMatchComputation.Failure.malformedWorld};return .string(name)}
        let count:Int
        if let a=w["match_reports"]?.array{count=a.count}else if let o=w["match_reports"]?.object{count=o.count}else{throw LocalManagedMatchComputation.Failure.unsupportedShape}
        let summary:LocalJSONValue = .object(["season":M032.n(careerSeason),"stage":w["calendar"]?["stage"] ?? .null,"matches_completed":M032.n(count),"fa_cup_winner":try name(w["cups"]?["FA Cup"]?["winner"]),"league_cup_winner":try name(w["cups"]?["League Cup"]?["winner"]),"national_league_promoted":try name(w["national_exchange"]?["promoted"]),"league_two_relegated":try name(w["national_exchange"]?["relegated"])])
        return Result(state:state,cupOrder:try M032.cupOrder(after:state.world,previous:cupOrder),summary:summary,gameWeek:52)
    }
}
