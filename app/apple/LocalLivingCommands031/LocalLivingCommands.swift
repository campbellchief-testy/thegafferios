import Foundation

/// Source traversal orders are explicit domain state, never inferred from dictionary iteration.
public struct LocalLivingCommandState {
    public let european: LocalEuropeanCompetitionState
    public let cupOrder: [String]
    public let planOrder: [String]
    public var world: LocalWorldState { european.world }
    public init(european: LocalEuropeanCompetitionState, cupOrder: [String], planOrder: [String]) throws {
        let value = european.world.state["cups"], keys: Set<String>
        if value == nil || value == .null { keys = [] }
        else if let rows = value?.object { keys = Set(rows.keys) }
        else if let rows = value?.array {
            let natural = rows.indices.map(String.init)
            guard cupOrder == natural else { throw LocalLivingCommands.Failure.invalidCupOrder }; keys = Set(natural)
        } else { throw LocalLivingCommands.Failure.unsupportedShape }
        guard cupOrder.count == Set(cupOrder).count, Set(cupOrder) == keys else { throw LocalLivingCommands.Failure.invalidCupOrder }
        _ = try LocalPlayerDevelopmentPlanState(world:european.world,planOrder:planOrder)
        self.european = european; self.cupOrder = cupOrder; self.planOrder = planOrder
    }
}
public enum LocalLivingCommand {
    case advanceUnemployedWeek, advancePreseasonWeek
    case setDevelopmentPlan(playerKey: Int, position: String, minutesGoal: Int)
    case addTrialist(position: String, trialMatches: Int)
    case signTrialist(key: String), retainTrialist(key: String), releaseTrialist(key: String)
    case requestStadium(capacity: Int), acknowledgeAppointment(id: String)
    case setJobInterest(consideringMoves: Bool), applyJob(clubName: String)
    case respondJobOffer(id: String, accept: Bool), respondApproach(idOrClubName: String, accept: Bool)
}
/// nil means no metadata patch; unemployment does not clear a career's stored club name.
public struct LocalLivingCareerMetadataChanges {
    public let clubName: String?
    public let season: Int?
    public let gameWeek: Int?
}
public struct LocalLivingCommandResult {
    public let state: LocalLivingCommandState
    public let careerMetadataChanges: LocalLivingCareerMetadataChanges
}

/// Complete pure LivingCareerService command computation, without transport or persistence admission.
public enum LocalLivingCommands {
    public enum Failure: Error, Equatable { case malformedWorld, unsupportedShape, invalidCupOrder, invalidArgument, arithmeticOverflow, unsupportedCupMutationOrder, business(String) }
    public static func apply(state input: LocalLivingCommandState, command: LocalLivingCommand, catalogue: LocalCountryCatalogue) throws -> LocalLivingCommandResult {
        try LocalLivingCommandSupport.validate(input.world)
        var career = LocalLivingCareer(world:input.world,catalogue:catalogue)
        try career.ensure()
        var competitionOrder = input.european.competitionOrder, cupOrder = input.cupOrder, planOrder = input.planOrder
        var metadataSeason: Int?, metadataWeek: Int?
        switch command {
        case .advanceUnemployedWeek:
            guard career.manager.matchString("status",default:"employed") == "unemployed" else { throw Failure.business("Only an unemployed manager can advance without a club fixture.") }
            let advanced = try LocalCPUCompetitionDays.advanceUnmanagedLeagueWeek(world:career.snapshot())
            guard let date = advanced.date else { throw Failure.business("There are no league fixtures left to process.") }
            career = LocalLivingCareer(world:advanced.world,catalogue:catalogue)
            career.calendar["tick"] = .integer(Int64(try LocalLivingCommandSupport.add(career.calendar.matchInt("tick"),1)))
            career.calendar["week"] = .integer(Int64(try LocalLivingCommandSupport.add(career.calendar.matchInt("week"),1)))
            _ = try career.advanceClock(); try career.processExpiredContracts()
            let assessed = try LocalAIManagerAssessment.assess(world:career.snapshot(),catalogue:catalogue,date:date)
            career = LocalLivingCareer(world:assessed,catalogue:catalogue)
            cupOrder = try LocalLivingCommandSupport.refreshedCupOrder(world:assessed,previous:cupOrder)
        case .advancePreseasonWeek:
            guard ["close-season","preseason-weeks"].contains(career.calendar.matchString("stage")) else { throw Failure.business("The pre-season programme is not currently active.") }
            guard career.manager.matchString("status",default:"employed") == "employed" else { throw Failure.business("Only an employed manager can advance the club close season.") }
            if career.calendar["stage"] == .string("close-season") {
                // Pending033: reached028/014 currently mutates cups in canonical order only. Do not silently execute a reversed source order.
                guard cupOrder == cupOrder.sorted(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}) else { throw Failure.unsupportedCupMutationOrder }
                let annual = try LocalLivingAnnualLifecycle.advanceSeason(state:LocalEuropeanCompetitionState(world:career.snapshot(),competitionOrder:competitionOrder),cupOrder:cupOrder,catalogue:catalogue)
                career = LocalLivingCareer(world:annual.world,catalogue:catalogue); try career.processExpiredContracts()
                let rolled = try LocalSeasonRuntime.rollover(state:LocalEuropeanCompetitionState(world:career.snapshot(),competitionOrder:annual.competitionOrder))
                career = LocalLivingCareer(world:rolled.world,catalogue:catalogue); competitionOrder = rolled.competitionOrder
                cupOrder = try LocalLivingCommandSupport.refreshedCupOrder(world:rolled.world,previous:cupOrder)
                metadataSeason = career.season; metadataWeek = 1
            }
            var world = try career.snapshot(); _ = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            career = LocalLivingCareer(world:world,catalogue:catalogue)
            let week = min(5,try LocalLivingCommandSupport.add(career.calendar.matchInt("close_season_week"),1))
            career.calendar["close_season_week"] = .integer(Int64(week))
            if week == 1 {
                let retired = try career.players.filter{ try $0["club_key"] == .integer(Int64(career.human)) && LocalLivingAnnualLifecycle.retiresThisSeason(player:$0) }.compactMap{$0["name"]}
                career.living["retirement_news"] = .object(["club_name":career.humanClub["name"]!,"players":.array(retired)])
            } else { career.living.removeValue(forKey:"retirement_news") }
            career.calendar["tick"] = .integer(Int64(try LocalLivingCommandSupport.add(career.calendar.matchInt("tick"),1)))
            if week == 5 { career.calendar["stage"] = .string("pre-season"); career.calendar["close_season_week"] = .integer(0) }
        case let .setDevelopmentPlan(key,position,minutes):
            let plans = try LocalPlayerDevelopmentPlans.set(state:LocalPlayerDevelopmentPlanState(world:career.snapshot(),planOrder:planOrder),playerKey:key,role:position,minutesGoal:minutes)
            career = LocalLivingCareer(world:plans.world,catalogue:catalogue); planOrder = plans.planOrder
        case let .addTrialist(position,matches): try LocalLivingCommandSupport.addTrialist(&career,position:position,matches:matches)
        case let .signTrialist(key): try LocalLivingCommandSupport.signTrialist(&career,key:key)
        case let .retainTrialist(key): try LocalLivingCommandSupport.retainTrialist(&career,key:key)
        case let .releaseTrialist(key): try LocalLivingCommandSupport.releaseTrialist(&career,key:key)
        case let .requestStadium(capacity): try LocalLivingCommandSupport.requestStadium(&career,capacity:capacity)
        case let .acknowledgeAppointment(id):
            try career.ensure()
            if let announcement = career.search["appointment_announcement"]?.object {
                guard announcement["appointment_id"] == .string(id) else { throw Failure.business("This appointment announcement is no longer current.") }; career.search["appointment_announcement"] = .null
            }
        case let .setJobInterest(considering): try career.ensure(); career.search["not_considering_moves_season"] = considering ? .null:.integer(Int64(career.season))
        case let .applyJob(name): try LocalLivingJobChanges.applyJob(&career,name:name)
        case let .respondJobOffer(id,accept): try LocalLivingJobChanges.respondOffer(&career,id:id,accept:accept)
        case let .respondApproach(id,accept): try LocalLivingJobChanges.respondApproach(&career,identifier:id,accept:accept)
        }
        let world = try career.snapshot(), employed = career.manager["status"] == .string("employed"), name = career.manager["club_name"]?.string
        let result = try LocalLivingCommandState(european:LocalEuropeanCompetitionState(world:world,competitionOrder:competitionOrder),cupOrder:cupOrder,planOrder:planOrder)
        return LocalLivingCommandResult(state:result,careerMetadataChanges:LocalLivingCareerMetadataChanges(clubName:employed && name?.isEmpty == false ? name:nil,season:metadataSeason,gameWeek:metadataWeek))
    }
}
