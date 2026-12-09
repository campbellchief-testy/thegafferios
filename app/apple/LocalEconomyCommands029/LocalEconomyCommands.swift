import Foundation

public enum LocalEconomyBudgetDirection: String { case transferToWage = "transfer-to-wage", wageToTransfer = "wage-to-transfer" }
public enum LocalEconomyContractDecision {
    case renew(playerKey: Int, weeklyWage: Int, years: Int, signingFee: Int)
    case releaseExpired(playerKey: Int)
}
public enum LocalEconomyCommand {
    case bid(playerKey: Int, amount: Int)
    case offerTransferContract(playerKey: Int, weeklyWage: Int, years: Int, signingFee: Int, agentFee: Int, promisedRole: String)
    case reopenTransferContract(playerKey: Int), cancelTransferContract(playerKey: Int)
    case renew(playerKey: Int, weeklyWage: Int, years: Int, signingFee: Int)
    case releaseExpiredPlayer(playerKey: Int), releasePlayer(playerKey: Int)
    case negotiateFreeAgent(key: String)
    case offerFreeAgentContract(key: String, weeklyWage: Int, years: Int, signingFee: Int, agentFee: Int, promisedRole: String)
    case reopenFreeAgentContract(key: String), cancelFreeAgentContract(key: String)
    case listPlayer(playerKey: Int), withdrawListing(playerKey: Int)
    case acceptOffer(key: String), rejectOffer(key: String)
    case shortlistPlayer(key: String), removeShortlistPlayer(key: String)
    case reviewOffers(keys: [String])
    case reallocateWageBudget, allocateBudget(direction: LocalEconomyBudgetDirection, weeklyAmount: Int)
    case marketTick, moveToReserves(playerKey: Int), moveToMainSquad(playerKey: Int)
}

/// Domain value plus the source associative rejection-history insertion order.
/// Persistence adapters must supply their actual decoded order; this type never infers it from map keys.
public struct LocalEconomyCommandState {
    public let world: LocalWorldState
    public let rejectedOfferOrder: [String]
    public init(world: LocalWorldState, rejectedOfferOrder: [String]) throws {
        let value = world.state["economy"]?["rejected_offers"], rows = try Self.rejectedRows(value)
        guard Set(rejectedOfferOrder).count == rejectedOfferOrder.count,
              Set(rejectedOfferOrder) == Set(rows.keys) else { throw LocalEconomyCommands.Failure.invalidArgument }
        if let values = value?.array {
            guard rejectedOfferOrder == values.indices.map(String.init) else { throw LocalEconomyCommands.Failure.invalidArgument }
        }
        self.world = world; self.rejectedOfferOrder = rejectedOfferOrder
    }
    internal static func rejectedRows(_ value: LocalJSONValue?) throws -> LocalEconomyObject {
        guard let value, value != .null else { return [:] }
        if let rows = value.object { return rows }
        if let rows = value.array { return Dictionary(uniqueKeysWithValues:rows.enumerated().map{(String($0.offset),$0.element)}) }
        throw LocalEconomyCommands.Failure.malformedWorld
    }
}

/// Pure EconomyService command computation. Storage admission, wallet and publication are caller-owned.
public enum LocalEconomyCommands {
    public enum Failure: Error, Equatable { case malformedWorld, unsupportedState, invalidArgument, arithmeticOverflow, business(String) }
    public static func apply(state: LocalEconomyCommandState, command: LocalEconomyCommand) throws -> LocalEconomyCommandState {
        var s = try LocalEconomyCommandSupport.prepare(state.world)
        var rejectedOfferOrder = state.rejectedOfferOrder
        // The reused ensure currently leaves rejected_offers untouched. Reject unexpected key changes rather than guessing their order.
        _ = try LocalEconomyCommandState(world:LocalWorldState(state:.object(s.root)),rejectedOfferOrder:rejectedOfferOrder)
        LocalEconomyCommandSupport.compact(&s)
        switch command {
        case let .bid(key,amount): try LocalTransferNegotiations.bid(&s,key:key,amount:amount)
        case let .offerTransferContract(key,wage,years,fee,agent,role): try LocalTransferNegotiations.offerTransfer(&s,key:key,wage:wage,years:years,fee:fee,agentFee:agent,role:role)
        case let .reopenTransferContract(key): try LocalTransferNegotiations.reopen(&s,key:.integer(Int64(try LocalEconomyCommandSupport.key(key))),free:false)
        case let .cancelTransferContract(key): try LocalTransferNegotiations.cancel(&s,key:.integer(Int64(try LocalEconomyCommandSupport.key(key))),free:false)
        case let .renew(key,wage,years,fee): try LocalEconomyCommandSupport.renew(&s,key:key,wage:wage,years:years,fee:fee)
        case let .releaseExpiredPlayer(key): try LocalEconomyCommandSupport.releaseExpired(&s,key:key)
        case let .releasePlayer(key): try LocalEconomyCommandSupport.release(&s,key:key)
        case let .negotiateFreeAgent(key): try LocalTransferNegotiations.negotiateFree(&s,key:key)
        case let .offerFreeAgentContract(key,wage,years,fee,agent,role): try LocalTransferNegotiations.offerFree(&s,key:key,wage:wage,years:years,fee:fee,agentFee:agent,role:role)
        case let .reopenFreeAgentContract(key): try LocalTransferNegotiations.reopen(&s,key:.string(try LocalEconomyCommandSupport.text(key)),free:true)
        case let .cancelFreeAgentContract(key): try LocalTransferNegotiations.cancel(&s,key:.string(try LocalEconomyCommandSupport.text(key)),free:true)
        case let .listPlayer(key): try LocalEconomyCommandSupport.list(&s,key:key,listed:true)
        case let .withdrawListing(key): try LocalEconomyCommandSupport.list(&s,key:key,listed:false)
        case let .acceptOffer(key): try LocalEconomyCommandSupport.offer(&s,key:key,accept:true,rejectedOfferOrder:&rejectedOfferOrder)
        case let .rejectOffer(key): try LocalEconomyCommandSupport.offer(&s,key:key,accept:false,rejectedOfferOrder:&rejectedOfferOrder)
        case let .shortlistPlayer(key): try LocalEconomyCommandSupport.shortlist(&s,key:key,add:true)
        case let .removeShortlistPlayer(key): try LocalEconomyCommandSupport.shortlist(&s,key:key,add:false)
        case let .reviewOffers(keys): try LocalEconomyCommandSupport.review(&s,keys:keys)
        case .reallocateWageBudget: try LocalEconomyCommandSupport.reallocate(&s)
        case let .allocateBudget(direction,amount): try LocalEconomyCommandSupport.allocate(&s,direction:direction,amount:amount)
        case .marketTick: try LocalWeeklyEconomy.tick(&s)
        case let .moveToReserves(key): try LocalEconomyCommandSupport.move(&s,key:key,status:"reserve")
        case let .moveToMainSquad(key): try LocalEconomyCommandSupport.move(&s,key:key,status:"main")
        }
        return try LocalEconomyCommandState(world:LocalWorldState(state:.object(s.root)),rejectedOfferOrder:rejectedOfferOrder)
    }
    public static func applyContractDecision(state: LocalEconomyCommandState, decision: LocalEconomyContractDecision) throws -> LocalEconomyCommandState {
        switch decision {
        case let .renew(key,wage,years,fee): return try apply(state:state,command:.renew(playerKey:key,weeklyWage:wage,years:years,signingFee:fee))
        case let .releaseExpired(key): return try apply(state:state,command:.releaseExpiredPlayer(playerKey:key))
        }
    }
    /// Lower source helper deliberately accepts empty/partial/duplicate keys, without ensure or compaction.
    public static func applyOfferReview(world: LocalWorldState, offerKeys: [String]) throws -> LocalWorldState {
        if offerKeys.isEmpty { return world }
        guard var root = world.state.object, var economy = root["economy"]?.object else { throw Failure.malformedWorld }
        economy["incoming_offers"] = try LocalEconomyCommandSupport.reviewed(economy["incoming_offers"],keys:offerKeys)
        root["economy"] = .object(economy)
        return try LocalWorldState(state:.object(root))
    }
}
