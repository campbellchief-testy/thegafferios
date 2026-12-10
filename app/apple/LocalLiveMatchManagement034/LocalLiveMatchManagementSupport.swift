import Foundation

internal enum LocalLiveMatchManagementSupport {
    typealias V = LocalJSONValue
    typealias Fields = [String:V]
    typealias Failure = LocalLiveMatchManagement.Failure
    static func integer(_ value: V?) throws -> Int {
        guard let value, value != .null else { return 0 }
        guard let raw = value.integer, let n = Int(exactly:raw) else { throw Failure.unsupportedShape }; return n
    }
    static func truth(_ value: V?) -> Bool {
        guard let value else { return false }
        switch value { case .null:return false; case let .bool(b):return b; case let .integer(n):return n != 0; case let .number(n):return n != 0; case let .string(s):return !s.isEmpty && s != "0"; case let .array(a):return !a.isEmpty; case let .object(o):return !o.isEmpty }
    }
    static func admit(fixtureIndex: Int, minute: Int, formation: String, lineup: [Int], outgoing: Int?, incoming: Int?, tactics: [String:String]?) throws {
        guard fixtureIndex >= -4, (0...120).contains(minute), LocalMatchRules.supportedFormations.contains(formation), lineup.count == 11, Set(lineup).count == 11, lineup.allSatisfy({$0 >= 0}) else { throw Failure.invalidRequest }
        // Reused suitability computes key*37+11. Fail before that arithmetic can overflow.
        guard lineup.allSatisfy({$0 <= (Int.max-11)/37}) else { throw Failure.arithmeticOverflow }
        if let outgoing, let incoming { guard outgoing >= 0, incoming >= 0, outgoing != incoming else { throw Failure.invalidRequest } }
        let pairs = ["positioning":["push-forward","stay-back"],"possession":["keep-ball","pass-quickly"],"passing":["long-passes","short-passes"],"aggression":["go-in-hard","avoid-injury"],"defence":["full-pitch","half-pitch"],"offside":["offside-trap","play-safe"],"marking":["man-to-man","zonal"]]
        for (key,values) in pairs { if let value = tactics?[key], !values.contains(value) { throw Failure.invalidRequest } }
    }
    static func indexed(_ collection: V?, index: Int) -> V? {
        if let rows = collection?.array { return rows.indices.contains(index) ? rows[index]:nil }
        return collection?.object?[String(index)]
    }
    static func report(_ world: LocalWorldState, fixtureIndex: Int) throws -> Fields {
        let value = fixtureIndex < 0 ? indexed(world.state["calendar"]?["friendly_match_reports"],index:fixtureIndex+4) : indexed(world.state["match_reports"],index:fixtureIndex)
        if let row = value?.object { return row }
        if value?.array != nil { return [:] } // Source is_array passes, then the absent live_management guard rejects.
        throw Failure.business(fixtureIndex < 0 ? "The selected friendly match report does not exist.":"The selected match report does not exist.")
    }
    static func replacing(_ collection: V?, index: Int, value: V) throws -> V {
        if var rows = collection?.array { guard rows.indices.contains(index) else { throw Failure.malformedWorld }; rows[index] = value; return .array(rows) }
        if var rows = collection?.object { guard rows[String(index)] != nil else { throw Failure.malformedWorld }; rows[String(index)] = value; return .object(rows) }
        throw Failure.malformedWorld
    }
    static func putReport(_ world: LocalWorldState, fixtureIndex: Int, report: V) throws -> LocalWorldState {
        guard var root = world.state.object else { throw Failure.malformedWorld }
        if fixtureIndex < 0 {
            guard var calendar = root["calendar"]?.object else { throw Failure.malformedWorld }
            calendar["friendly_match_reports"] = try replacing(calendar["friendly_match_reports"],index:fixtureIndex+4,value:report); root["calendar"] = .object(calendar)
        } else { root["match_reports"] = try replacing(root["match_reports"],index:fixtureIndex,value:report) }
        return try LocalWorldState(state:.object(root))
    }
    static func players(_ world: LocalWorldState) throws -> [Int:Fields] {
        guard let values = world.state["players"]?.array, world.state["human_club_key"]?.integer != nil else { throw Failure.malformedWorld }
        var keyed: [Int:Fields] = [:]
        // array_column(...,null,'player_key') keeps the final row for duplicate integer IDs.
        for value in values { guard let player = value.object, let raw = player["player_key"]?.integer, let key = Int(exactly:raw) else { throw Failure.unsupportedShape }; keyed[key] = player }
        return keyed
    }
    static func lineup(_ value: V?) throws -> [Int] {
        guard let values = value?.array else { throw Failure.unsupportedShape }
        return try values.map{value in guard value.integer != nil else { throw Failure.unsupportedShape }; return try integer(value)}
    }
    static func assertManagedLineup(world: LocalWorldState, players: [Int:Fields], lineup: [Int], formation: String) throws {
        guard lineup.count == 11, Set(lineup).count == 11 else { throw Failure.business("The live formation must contain eleven distinct players.") }
        let human = try integer(world.state["human_club_key"]), roles = LocalMatchRules.roles(for:formation)
        for (index,key) in lineup.enumerated() {
            guard let player = players[key], try integer(player["club_key"]) == human else { throw Failure.business("Every live-match player must belong to your club.") }
            if player["position"] == .string("Goalkeeper") && roles[index] != "Goalkeeper" {
                guard let name = player["name"]?.string else { throw Failure.unsupportedShape }; throw Failure.business("\(name) is a goalkeeper and can only play in goal.")
            }
        }
    }
    static func assertSamePlayers(_ expected: [Int],_ actual: [Int]) throws {
        guard expected.sorted() == actual.sorted() else { throw Failure.business("The live formation may only rearrange players currently on the pitch.") }
    }
    static func aliases(_ value: V?) throws -> Fields {
        guard let value, value != .null else { return [:] }
        if let rows = value.object { return rows }
        if let rows = value.array { return Dictionary(uniqueKeysWithValues:rows.enumerated().map{(String($0.offset),$0.element)}) }
        throw Failure.unsupportedShape
    }
    static func validateAliasOrder(_ value:V?,order:[String])throws {
        let rows=try aliases(value),natural=(0..<rows.count).map(String.init)
        guard Set(order).count==order.count,Set(order)==Set(rows.keys)else{throw Failure.unsupportedShape}
        if value==nil || value == .null {guard order.isEmpty else{throw Failure.unsupportedShape}}
        else if value?.array != nil {guard order==natural else{throw Failure.unsupportedShape}}
        else {
            // A PHP array with precisely these integer keys in natural order is a list, not a map.
            guard order != natural else{throw Failure.unsupportedShape}
        }
    }
    static func changedAliases(_ original:V?,order inputOrder:[String],outgoing:Int,incoming:Int)throws->(value:V,order:[String]) {
        try validateAliasOrder(original,order:inputOrder)
        var rows=try aliases(original),order=inputOrder
        let incomingKey=String(incoming),outgoingKey=String(outgoing),alias=rows[outgoingKey] ?? .null
        // Source assignment first: retain incoming position if present, otherwise append it.
        if rows[incomingKey]==nil {order.append(incomingKey)}
        rows[incomingKey]=alias
        rows.removeValue(forKey:outgoingKey);order.removeAll{$0==outgoingKey}
        let natural=(0..<rows.count).map(String.init)
        return (order==natural ? .array(order.map{rows[$0]!}):.object(rows),order)
    }
    static func changedAliases(_ original: V?, outgoing: Int, incoming: Int) throws -> V {
        var rows = try aliases(original), knownOrder: [String]?
        if let list = original?.array { knownOrder = list.indices.map(String.init) }
        else if original == nil || original == .null { knownOrder = [] }
        let incomingKey = String(incoming), outgoingKey = String(outgoing), alias = rows[outgoingKey] ?? .null
        if let order = knownOrder { knownOrder = order.contains(incomingKey) ? order:order+[incomingKey] }
        rows[incomingKey] = alias; rows.removeValue(forKey:outgoingKey)
        knownOrder = knownOrder?.filter{$0 != outgoingKey}
        let natural = (0..<rows.count).map(String.init)
        if let order = knownOrder { return order == natural ? .array(order.map{rows[$0]!}):.object(rows) }
        if Set(rows.keys) == Set(natural) {
            // Raw object input has no insertion sidecar. Do not invent whether a newly contiguous map is a PHP list.
            guard rows.count <= 1 else { throw Failure.unsupportedShape }; return .array(natural.map{rows[$0]!})
        }
        return .object(rows)
    }
    static func substitute(_ management: inout Fields, lineup: [Int], outgoing: Int, incoming: Int, engineNameOrder:inout [String]?) throws {
        let used = try integer(management["substitutions_used"])
        guard used < 3 else { throw Failure.business("All three substitutions have already been used.") }
        let current = try self.lineup(management["lineup"]), bench = try self.lineup(management["bench"])
        guard current.contains(outgoing), bench.contains(incoming) else { throw Failure.business("Choose an active player and an unused substitute.") }
        let expected = current.map{$0 == outgoing ? incoming:$0}; try assertSamePlayers(expected,lineup)
        management["bench"] = .array(bench.filter{$0 != incoming}.map{.integer(Int64($0))})
        if let order=engineNameOrder {
            let updated=try changedAliases(management["engine_names"],order:order,outgoing:outgoing,incoming:incoming)
            management["engine_names"]=updated.value;engineNameOrder=updated.order
        }else{management["engine_names"] = try changedAliases(management["engine_names"],outgoing:outgoing,incoming:incoming)}
        let (next,overflow) = used.addingReportingOverflow(1); guard !overflow else { throw Failure.arithmeticOverflow }; management["substitutions_used"] = .integer(Int64(next))
    }
    static func tactics(_ value: V?) throws -> [String:String] {
        guard let value, value != .null else { return [:] }
        if let fields = value.object { return fields.compactMapValues(\.string) }
        if value.array != nil { return [:] }
        throw Failure.unsupportedShape
    }
    static func adjustments(_ value: V?) throws -> [V] {
        if value == nil || value == .null || value == .object([:]) { return [] }
        guard let values = value?.array else { throw Failure.unsupportedShape }; return values
    }
    static func aliasString(_ value: V) throws -> String {
        switch value {
        case let .string(s): return s
        case let .integer(n): return String(n)
        case let .bool(b): return b ? "1":""
        case .null: return ""
        default: throw Failure.unsupportedShape
        }
    }
    static func publicLineup(players: [Int:Fields], management: Fields, lineup: [Int], formation: String, tactics: [String:String]) throws -> [V] {
        guard let side = management["side"]?.string else { throw Failure.unsupportedShape }
        let roles = LocalMatchRules.roles(for:formation), names = try aliases(management["engine_names"])
        var occurrences: [String:Int] = [:], result: [V] = []
        for (index,key) in lineup.enumerated() {
            guard let player = players[key], let name = player["name"]?.string, let position = player["position"]?.string,
                  LocalWorldPlayers.positions.contains(position), let skill = player["skill"]?.string else { throw Failure.unsupportedShape }
            let role = roles[index], occurrence = occurrences[role,default:0]; occurrences[role] = occurrence+1
            let anchor = LocalSpatialPositioning.anchor(role:role,occurrence:occurrence,side:side,attacking:false,tactics:tactics)
            let stored = names[String(key)], engineName = try aliasString(stored == nil || stored == .null ? .string(name):stored!)
            result.append(.object(["selection_key":.integer(Int64(key)),"name":.string(name),"engine_name":.string(engineName),"position":.string(position),"assigned_role":.string(role),"suitability":.string(LocalMatchRules.suitability(natural:position,assigned:role,formation:formation,playerKey:key,skill:skill).label),"skill":.string(skill),"frame_anchor":.object(["x":.integer(Int64(LocalPitch.percentX(anchor.x))),"y":.integer(Int64(LocalPitch.percentY(anchor.y)))])]))
        }
        return result
    }
}
