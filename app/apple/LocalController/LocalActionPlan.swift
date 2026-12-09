import Foundation

public enum LocalControllerFailure: Error, Equatable {
    case staleContext, busy, invalidInput, unsupportedProgression, incompatiblePending, malformedRecord
}
/// Trusted native build/resource binding. Host supplies a bundled build-generated manifest hash;
/// neither source-path scans nor a client version string are a compatibility authority.
public struct LocalRuleBinding: Equatable {
    public let ruleManifestSHA256: String
    public init(ruleManifestSHA256: String) throws {
        guard LocalStoreCodec.isHash(ruleManifestSHA256) else { throw LocalControllerFailure.invalidInput }
        self.ruleManifestSHA256 = ruleManifestSHA256
    }
    var json: LocalJSONValue { .object(["planSchema":.integer(1),"worldSchema":.integer(1),"careerRecordSchema":.integer(1),"ruleManifestSHA256":.string(ruleManifestSHA256),"worldBundleSHA256":.string(GameDataBundle.sha256),"countryCatalogueSHA256":.string(LocalCountryCatalogue.sha256)]) }
}
public struct LocalOrigin: Equatable, Sendable {
    public let nativeAccountEpoch: String, viewEpoch: String
    public init(nativeAccountEpoch: String, viewEpoch: String) { self.nativeAccountEpoch = nativeAccountEpoch; self.viewEpoch = viewEpoch }
}
/// Typed native requests. A later bridge resolves setup handles, never raw world/seed/paths.
public enum LocalGameAction {
    case create(name:String, club:String, country:String)
    case play(selection:LocalMatchSelection, mode:LocalPlaybackMode)
    case playNext(fixtureIndex:Int, selection:LocalMatchSelection, mode:LocalPlaybackMode)
    case weekly, acknowledgeWeekly
    case renew(playerKey:Int, wage:Int, years:Int, fee:Int)
    case releasePlayer(Int), signTrialist(String), retainTrialist(String), releaseTrialist(String)
    case reviewOffers, saveCurrent
    var stored: LocalStoredAction {
        switch self {
        case .create: return .createCareer
        case .play: return .playFirstFriendly
        case .playNext: return .playNextFriendly
        case .weekly: return .processWeekly
        case .acknowledgeWeekly: return .acknowledgeWeekly
        case .renew: return .renewPlayer
        case .releasePlayer: return .releasePlayer
        case .signTrialist: return .signTrialist
        case .retainTrialist: return .retainTrialist
        case .releaseTrialist: return .releaseTrialist
        case .reviewOffers: return .reviewOffers
        case .saveCurrent: return .saveCareer
        }
    }
    func parameters(seed: Int64?, offerKeys: [String]) throws -> LocalJSONValue {
        switch self {
        case let .create(name,club,country):
            guard let seed = seed, !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, name.utf8.count <= 128, !club.isEmpty, club.utf8.count <= 4096, !country.isEmpty else { throw LocalControllerFailure.invalidInput }
            return .object(["name":.string(name),"club":.string(club),"country":.string(country),"seed":.integer(seed)])
        case let .play(selection,mode): return .object(["selection":try Self.selectionJSON(selection),"mode":.string(mode.rawValue)])
        case let .playNext(index,selection,mode):
            guard [-3,-2,-1].contains(index) else { throw LocalControllerFailure.invalidInput }
            return .object(["fixtureIndex":.integer(Int64(index)),"selection":try Self.selectionJSON(selection),"mode":.string(mode.rawValue)])
        case let .renew(key,wage,years,fee): return .object(["playerKey":.integer(Int64(key)),"wage":.integer(Int64(wage)),"years":.integer(Int64(years)),"fee":.integer(Int64(fee))])
        case let .releasePlayer(key): return .object(["playerKey":.integer(Int64(key))])
        case let .signTrialist(key), let .retainTrialist(key), let .releaseTrialist(key): return .object(["trialistKey":.string(key)])
        case .reviewOffers: return .object(["offerKeys":.array(offerKeys.map(LocalJSONValue.string))])
        default: return .object([:])
        }
    }
    static func selectionJSON(_ s: LocalMatchSelection) throws -> LocalJSONValue {
        guard s.starting.count == 11, s.bench.count <= 5, Set(s.starting+s.bench).count == s.starting.count+s.bench.count, (s.starting+s.bench).allSatisfy({$0 >= 0}) else { throw LocalControllerFailure.invalidInput }
        guard LocalMatchRules.supportedFormations.contains(s.formation), ["defensive","cautious","balanced","attacking","all-out"].contains(s.mentality), s.plannedSubstitutions.count <= 3 else { throw LocalControllerFailure.invalidInput }
        let choices = ["positioning":["stay-back","push-forward"],"possession":["keep-ball","pass-quickly"],"passing":["short-passes","long-passes"],"aggression":["avoid-injury","go-in-hard"],"defence":["half-pitch","full-pitch"],"offside":["play-safe","offside-trap"],"marking":["zonal","man-to-man"]]
        guard Set(s.tactics.keys) == Set(choices.keys), s.tactics.allSatisfy({choices[$0.key]?.contains($0.value) == true}) else { throw LocalControllerFailure.invalidInput }
        for (key,tactics) in s.individualTactics {
            guard (s.starting+s.bench).contains(key), tactics.allSatisfy({choices[$0.key]?.contains($0.value) == true}) else { throw LocalControllerFailure.invalidInput }
        }
        var outgoing = Set<Int64>(), incoming = Set<Int64>()
        for plan in s.plannedSubstitutions {
            guard let d = plan.object, Set(d.keys).isSubset(of:["outgoing_player_key","incoming_player_key","earliest_minute","new_formation","new_slot_index"]),
                  let out = d["outgoing_player_key"]?.integer, let inc = d["incoming_player_key"]?.integer, let minute = d["earliest_minute"]?.integer,
                  s.starting.contains(Int(out)), s.bench.contains(Int(inc)), outgoing.insert(out).inserted, incoming.insert(inc).inserted, out != inc, (1...120).contains(minute) else { throw LocalControllerFailure.invalidInput }
            if let f = d["new_formation"] { guard let text = f.string, LocalMatchRules.supportedFormations.contains(text) else { throw LocalControllerFailure.invalidInput } }
            if let slot = d["new_slot_index"] { guard let n = slot.integer, (0...10).contains(n) else { throw LocalControllerFailure.invalidInput } }
        }
        return .object(["starting":.array(s.starting.map{.integer(Int64($0))}),"bench":.array(s.bench.map{.integer(Int64($0))}),"formation":.string(s.formation),"mentality":.string(s.mentality),"tactics":.object(s.tactics.mapValues(LocalJSONValue.string)),"individual_tactics":.object(Dictionary(uniqueKeysWithValues:s.individualTactics.map{(String($0.key),.object($0.value.mapValues(LocalJSONValue.string)))})),"planned_substitutions":.array(s.plannedSubstitutions)])
    }
    static func selection(_ value: LocalJSONValue) throws -> LocalMatchSelection {
        let d = try LocalStoreCodec.object(value,keys:["starting","bench","formation","mentality","tactics","individual_tactics","planned_substitutions"])
        func ints(_ k:String) throws -> [Int] { guard let a = d[k]?.array else { throw LocalControllerFailure.invalidInput }; return try a.map{guard let n = $0.integer, n >= 0, n <= LocalStoreCodec.maximumRevision else { throw LocalControllerFailure.invalidInput }; return Int(n)} }
        func strings(_ v:LocalJSONValue?) throws -> [String:String] { guard let o = v?.object else { throw LocalControllerFailure.invalidInput }; return try o.mapValues{guard let s = $0.string else { throw LocalControllerFailure.invalidInput }; return s} }
        guard let raw = d["individual_tactics"]?.object, let plans = d["planned_substitutions"]?.array else { throw LocalControllerFailure.invalidInput }
        var individual:[Int:[String:String]] = [:]
        for (k,v) in raw { guard let n = Int(k), n >= 0, String(n) == k else { throw LocalControllerFailure.invalidInput }; individual[n] = try strings(v) }
        let s = try LocalMatchSelection(starting:ints("starting"),bench:ints("bench"),formation:LocalStoreCodec.string(d,"formation"),mentality:LocalStoreCodec.string(d,"mentality"),tactics:strings(d["tactics"]),individualTactics:individual,plannedSubstitutions:plans)
        _ = try selectionJSON(s); return s
    }
    static func decode(_ action: LocalStoredAction, _ value: LocalJSONValue) throws -> LocalGameAction {
        guard let d = value.object else { throw LocalControllerFailure.invalidInput }
        func exact(_ keys:Set<String>) throws { guard Set(d.keys) == keys else { throw LocalControllerFailure.invalidInput } }
        func text(_ k:String) throws -> String { try LocalStoreCodec.string(d,k) }
        func int(_ k:String) throws -> Int { Int(try LocalStoreCodec.integer(d,k)) }
        switch action {
        case .createCareer: try exact(["name","club","country","seed"]); guard d["seed"]?.integer != nil else { throw LocalControllerFailure.invalidInput }; return try .create(name:text("name"),club:text("club"),country:text("country"))
        case .playFirstFriendly: try exact(["selection","mode"]); guard let mode = LocalPlaybackMode(rawValue:try text("mode")) else { throw LocalControllerFailure.invalidInput }; return try .play(selection:selection(d["selection"]!),mode:mode)
        case .playNextFriendly:
            try exact(["fixtureIndex","selection","mode"])
            guard let index = d["fixtureIndex"]?.integer, [-3,-2,-1].contains(index), let mode = LocalPlaybackMode(rawValue:try text("mode")) else { throw LocalControllerFailure.invalidInput }
            return try .playNext(fixtureIndex:Int(index),selection:selection(d["selection"]!),mode:mode)
        case .renewPlayer: try exact(["playerKey","wage","years","fee"]); return try .renew(playerKey:int("playerKey"),wage:int("wage"),years:int("years"),fee:int("fee"))
        case .releasePlayer: try exact(["playerKey"]); return try .releasePlayer(int("playerKey"))
        case .signTrialist,.retainTrialist,.releaseTrialist: try exact(["trialistKey"]); let k = try text("trialistKey"); return action == .signTrialist ? .signTrialist(k) : action == .retainTrialist ? .retainTrialist(k) : .releaseTrialist(k)
        case .reviewOffers: try exact(["offerKeys"]); guard let keys = d["offerKeys"]?.array, keys.allSatisfy({$0.string != nil}) else { throw LocalControllerFailure.invalidInput }; return .reviewOffers
        case .processWeekly: try exact([]); return .weekly
        case .acknowledgeWeekly: try exact([]); return .acknowledgeWeekly
        case .saveCareer: try exact([]); return .saveCurrent
        }
    }
}
