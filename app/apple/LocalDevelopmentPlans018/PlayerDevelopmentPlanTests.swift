import Foundation
import CryptoKit
import Darwin

@main struct PlayerDevelopmentPlanTests {
    typealias V = LocalJSONValue
    typealias S = LocalPlayerDevelopmentPlanState
    static var checks = 0
    enum TestFailure: Error { case failed(String) }
    static func check(_ value: Bool,_ label: String) throws { checks += 1;if !value { throw TestFailure.failed(label) } }
    static func load(_ url: URL) throws -> V { try V.decode(Data(contentsOf:url)) }
    static func field(_ v: V,_ key: String) throws -> V { guard let x = v[key] else { throw TestFailure.failed("Missing "+key) };return x }
    static func text(_ v: V,_ key: String) throws -> String { guard let x = v[key]?.string else { throw TestFailure.failed("Text "+key) };return x }
    static func int(_ v: V,_ key: String) throws -> Int { guard let n = v[key]?.integer,let x = Int(exactly:n) else { throw TestFailure.failed("Integer "+key) };return x }
    static func rows(_ v: V,_ key: String) throws -> [V] { guard let x = v[key]?.array else { throw TestFailure.failed("Array "+key) };return x }
    static func order(_ v: V,_ key: String) throws -> [String] { try rows(v,key).map { guard let s = $0.string else { throw TestFailure.failed("Order string") };return s } }
    // This is test-only PHP SnapshotCodec number serialization, not output normalization.
    static func canonical(_ v: V) throws -> Data {
        switch v {
        case .number(let n):return Data(try LocalPHPNumber.canonicalScalar(n).utf8)
        case .array(let a):var out = Data("[".utf8);for (i,x) in a.enumerated() { if i > 0 { out.append(44) };out.append(try canonical(x)) };out.append(93);return out
        case .object(let o):var out = Data("{".utf8);for (i,k) in o.keys.sorted(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}).enumerated() { if i > 0 { out.append(44) };out.append(try V.string(k).encoded());out.append(58);out.append(try canonical(o[k]!)) };out.append(125);return out
        default:return try v.encoded()
        }
    }
    static func hash(_ v: V) throws -> String { SHA256.hash(data:try canonical(v)).map{String(format:"%02x",$0)}.joined() }
    static func equal(_ actual: V,_ expected: V,_ path: String) throws {
        checks += 1
        switch (actual,expected) {
        case (.array(let a),.array(let b)):
            guard a.count == b.count else { throw TestFailure.failed(path+" array count") };for i in a.indices { try equal(a[i],b[i],path+"[\(i)]") }
        case (.object(let a),.object(let b)):
            guard Set(a.keys) == Set(b.keys) else { throw TestFailure.failed(path+" object keys") };for k in b.keys.sorted() { try equal(a[k]!,b[k]!,path+"."+k) }
        case (.number(let a),.number(let b)):
            guard a.bitPattern == b.bitPattern else { throw TestFailure.failed(path+" float bits") }
        default:guard actual == expected else { throw TestFailure.failed(path+" value/type") }
        }
    }
    static func get(_ v: V,_ path: [V]) throws -> V {
        guard let head = path.first else { return v }
        let child: V
        if let key = head.string,let x = v[key] { child = x }
        else if let n = head.integer,let a = v.array,n >= 0,n < a.count { child = a[Int(n)] }
        else { throw TestFailure.failed("Missing float path") }
        return try get(child,Array(path.dropFirst()))
    }
    static func patch(_ v: V,_ path: [V],_ value: V?,_ remove: Bool) throws -> V {
        guard let head = path.first else { guard let value = value,!remove else { throw TestFailure.failed("Remove root") };return value }
        let tail = Array(path.dropFirst())
        if let key = head.string,var o = v.object {
            if tail.isEmpty && remove { o.removeValue(forKey:key) }
            else { o[key] = try patch(o[key] ?? .object([:]),tail,value,remove) };return .object(o)
        }
        if let n = head.integer,var a = v.array,n >= 0,n < a.count {
            if tail.isEmpty && remove { a.remove(at:Int(n)) } else { a[Int(n)] = try patch(a[Int(n)],tail,value,remove) };return .array(a)
        }
        throw TestFailure.failed("Invalid declared patch path")
    }
    static func patched(_ v: V,_ patches: [V]) throws -> V {
        var out = v
        for p in patches { out = try patch(out,rows(p,"path"),p["value"],p["remove"] == .bool(true)) };return out
    }
    static func floatPaths(_ v: V,_ expected: [V]) throws {
        var count = 0
        func visit(_ x: V) {
            switch x { case .number:count += 1;case .array(let a):for x in a { visit(x) };case .object(let o):for x in o.values { visit(x) };default:break }
        };visit(v);try check(count == expected.count,"exact PHP float count")
        for row in expected {
            let x = try get(v,rows(row,"path"));guard case .number(let n) = x else { throw TestFailure.failed("PHP float type erased") }
            try check(row["php_type"] == .string("float"),"PHP float tag")
            try check(String(format:"%016llx",n.bitPattern) == text(row,"ieee754_be_hex"),"PHP IEEE bits")
            let wrapped = V.object(["value":x]);try check(String(data:canonical(wrapped),encoding:.utf8) == text(row,"canonical"),"PHP wrapped number bytes")
        }
    }
    static func sameFailure(_ actual: LocalPlayerDevelopmentPlans.Failure,_ expected: LocalPlayerDevelopmentPlans.Failure) -> Bool {
        switch (actual,expected) {
        case (.malformedWorld,.malformedWorld),(.invalidPlanOrder,.invalidPlanOrder),(.unsupportedPlanShape,.unsupportedPlanShape),(.ineligiblePlayer,.ineligiblePlayer),(.invalidGoalOrRole,.invalidGoalOrRole),(.arithmeticOverflow,.arithmeticOverflow):return true
        default:return false
        }
    }
    static func sourceRejection(_ recorded: V) throws -> LocalPlayerDevelopmentPlans.Failure {
        try check(recorded["class"] == .string("DomainException"),"actual PHP rejection class")
        switch try text(recorded,"message") {
        case "Development plans are available for players aged 23 or younger at your current club.":return .ineligiblePlayer
        case "Choose a suitable outfield or goalkeeper role and a target from 90 to 6000 competitive minutes.":return .invalidGoalOrRole
        default:throw TestFailure.failed("Unrecognized actual PHP rejection message")
        }
    }
    static func set(_ s: S,_ a: V) throws -> S { try LocalPlayerDevelopmentPlans.set(state:s,playerKey:int(a,"player_key"),role:text(a,"role"),minutesGoal:int(a,"minutes_goal")) }
    struct ContextIdentity { let worldSHA: String;let resultSHA: String;let planOrder: [String] }
    static func validateContexts(_ url: URL) throws -> [String:ContextIdentity] {
        guard let fullContexts = try load(url).array else { throw TestFailure.failed("Full contexts frame required") }
        var compact: [String:ContextIdentity] = [:]
        for c in fullContexts {
            let id = try text(c,"id"),world = try field(c,"world"),result = try field(c,"result")
            let worldSHA = try text(c,"world_sha256"),resultSHA = try text(c,"result_sha256"),sourceOrder = try order(c,"plan_order")
            try check(try hash(world) == worldSHA,"complete genuine context world")
            try check(try hash(result) == resultSHA,"complete genuine private result")
            _ = try S(world:LocalWorldState(state:world),planOrder:sourceOrder)
            try check(compact[id] == nil,"unique context ID")
            compact[id] = ContextIdentity(worldSHA:worldSHA,resultSHA:resultSHA,planOrder:sourceOrder)
        }
        try check(Set(compact.keys) == ["actual-home","actual-away"],"exact genuine context identities")
        return compact // Full worlds/results are released before any case frame is decoded.
    }
    static func runCase(_ row: V,_ contexts: [String:ContextIdentity]) throws {
        let id = try text(row,"id"),contextID = try text(row,"context_id")
        guard let context = contexts[contextID] else { throw TestFailure.failed("Unknown case context") }
        var world = try field(row,"input_world"),result = try field(row,"input_result")
        try check(try hash(result) == context.resultSHA,id+" complete INITIAL private result identity")
        if row["codec_boundary"] != .null {
            // Only this declared ACTUAL persisted-boundary case canonical-loads its input.
            let canonicalInput = try canonical(world)
            try check(SHA256.hash(data:canonicalInput).map{String(format:"%02x",$0)}.joined() == text(row,"input_world_sha256"),id+" reopen bytes")
            world = try V.decode(canonicalInput)
            let keys = world["living"]?["development_plans"]?.object?.keys.sorted(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}) ?? []
            try check(keys == order(row,"input_plan_order"),id+" actual reopen traversal")
        }
        try check(try hash(world) == text(row,"input_world_sha256"),id+" constructed preworld")
        try floatPaths(world,rows(row,"input_float_paths"))
        var state = try S(world:LocalWorldState(state:world),planOrder:order(row,"input_plan_order"))
        for (i,step) in try rows(row,"steps").enumerated() {
            let phase = id+" step\(i)",originalState = state
            let changed = try patched(state.world.state,rows(step,"declared_patches"))
            result = try patched(result,rows(step,"result_patches"))
            state = try S(world:LocalWorldState(state:changed),planOrder:order(step,"plan_order_before"))
            try check(try hash(state.world.state) == text(step,"before_world_sha256"),phase+" prehash")
            try check(try hash(result) == text(step,"result_sha256"),phase+" genuine/derived result hash")
            let before = state,args = try field(step,"arguments"),expected = try field(step,"expected_world")
            switch try text(step,"operation") {
            case "set":state = try set(state,args)
            case "recordMatch":state = try LocalPlayerDevelopmentPlans.recordMatch(state:state,result:result,fixtureIndex:int(args,"fixture_index"))
            case "recordSubstitution":state = try LocalPlayerDevelopmentPlans.recordSubstitution(state:state,fixtureIndex:int(args,"fixture_index"),season:int(args,"season"),minute:int(args,"minute"),duration:int(args,"duration"),outgoing:int(args,"outgoing"),incoming:int(args,"incoming"))
            case "set_rejections":
                let calls = try rows(args,"calls"),errors = try rows(step,"expected_errors")
                try check(calls.count == errors.count,phase+" every actual exception retained")
                for (j,call) in calls.enumerated() {
                    let expectedFailure = try sourceRejection(field(errors[j],"exception"))
                    var caught: LocalPlayerDevelopmentPlans.Failure?
                    do { _ = try set(state,call) }
                    catch let failure as LocalPlayerDevelopmentPlans.Failure { caught = failure }
                    try check(caught.map{sameFailure($0,expectedFailure)} == true,phase+" exact source rejection\(j)")
                    try equal(call,field(errors[j],"arguments"),phase+" rejected arguments")
                    try check(errors[j]["strict_PHP_world_equal"] == .bool(true),"strict PHP world unchanged")
                    try check(try hash(state.world.state) == text(errors[j],"before_world_sha256") && hash(state.world.state) == text(errors[j],"after_world_sha256"),"each rejected pre/post hash")
                    try check(state.planOrder == order(errors[j],"plan_order_before") && state.planOrder == order(errors[j],"plan_order_after"),"each rejected traversal unchanged")
                    try equal(state.world.state,expected,phase+" full rejection\(j)")
                    try check(state == before,"native value rollback after every call")
                }
            default:throw TestFailure.failed("Unknown source method")
            }
            try check(before.world.state == changed,phase+" immutable method input")
            try check(try hash(state.world.state) == text(step,"world_sha256"),phase+" exact canonical posthash")
            try equal(state.world.state,expected,phase+" complete world")
            try check(state.planOrder == order(step,"expected_plan_order"),phase+" exact output order")
            try floatPaths(state.world.state,rows(step,"float_paths"))
            let view = try LocalPlayerDevelopmentPlans.view(state:state)
            try equal(view,field(step,"expected_view"),phase+" complete view")
            try floatPaths(view,rows(step,"view_float_paths"))
            try check(try hash(state.world.state) == text(step,"view_world_sha256_after"),phase+" view pure")
            try check(step["expected_return"] == .null,"PHP void result")
            if let observation = step["participant_observation"],observation != .null {
                let kind = try text(observation,"kind"),human = try int(state.world.state,"human_club_key")
                let sourcePlans = state.world.state["living"]?["development_plans"]
                try equal(sourcePlans?["\(human)-0"]?["last_match_minutes"] ?? .null,field(observation,"player0_last_minutes"),"nonvacuous player0 "+kind)
                try equal(sourcePlans?["\(human)-1"]?["last_match_minutes"] ?? .null,field(observation,"player1_last_minutes"),"nonvacuous player1 "+kind)
                let keys = try rows(observation,"actual_participant_keys")
                switch kind { case "false","null":try check(keys == [.string("")],"actual PHP empty-text key")
                case "missing":try check(keys.isEmpty,"actual PHP missing member skipped")
                case "true":try check(keys == [.integer(1)],"actual PHP true key1")
                case "integer0":try check(keys == [.integer(0)],"actual PHP int0 key")
                default:throw TestFailure.failed("Unknown participant probe") }
            }
            _ = originalState // Original pre-patch value remains independently retained by Swift value semantics.
            print("PASS \(phase)");fflush(stdout)
        }
    }
    static func adapterControls() throws {
        let empty = try S(world:LocalWorldState(state:.object([:])),planOrder:[])
        func rejected(_ expected: LocalPlayerDevelopmentPlans.Failure,_ f: () throws -> Void,_ label: String) throws {
            var caught: LocalPlayerDevelopmentPlans.Failure?;do { try f() } catch let failure as LocalPlayerDevelopmentPlans.Failure { caught = failure };try check(caught.map{sameFailure($0,expected)} == true,label)
        }
        let arrayWorld = try LocalWorldState(state:.object(["living":.object(["development_plans":.array([.object([:]),.object([:])])])]))
        try rejected(.invalidPlanOrder,{_ = try S(world:arrayWorld,planOrder:["1","0"])},"labelled adapter array definitive order")
        _ = try S(world:arrayWorld,planOrder:["0","1"])
        try rejected(.invalidPlanOrder,{_ = try S(world:arrayWorld,planOrder:["0","0"])},"duplicate order")
        try rejected(.invalidPlanOrder,{_ = try S(world:arrayWorld,planOrder:["0"])},"missing order")
        for value in [V.null,.array([]),.object([:])] { _ = try S(world:LocalWorldState(state:.object(["living":.object(["development_plans":value])])),planOrder:[]) }
        let mapWorld = try LocalWorldState(state:.object(["living":.object(["development_plans":.object(["0":.object([:]),"1":.object([:])])])]))
        try rejected(.unsupportedPlanShape,{_ = try S(world:mapWorld,planOrder:["1","0"])},"labelled adapter numeric contiguous map unsupported")
        try rejected(.malformedWorld,{_ = try LocalPlayerDevelopmentPlans.recordMatch(state:empty,result:.object(["ratings":.null]),fixtureIndex:0)},"malformed ratings rejected before empty plan return")
        try check(try LocalPlayerDevelopmentPlans.recordMatch(state:empty,result:.object(["ratings":.array([])]),fixtureIndex:0) == empty,"valid empty plans unchanged")
        try check(try LocalPlayerDevelopmentPlans.recordSubstitution(state:empty,fixtureIndex:-1,season:1,minute:Int.min,duration:Int.max,outgoing:0,incoming:0) == empty,"negative substitution immediate no-op")
        let plan: V = .object(["club_key":.integer(0),"player_key":.integer(0),"season":.integer(1),"last_fixture_index":.integer(0),"minutes":.integer(0),"matches_reviewed":.integer(1),"last_match_minutes":.integer(0),"last_entry_minute":.integer(0)])
        let s = try S(world:LocalWorldState(state:.object(["human_club_key":.integer(0),"living":.object(["development_plans":.object(["0-0":plan])])])),planOrder:["0-0"])
        try rejected(.arithmeticOverflow,{_ = try LocalPlayerDevelopmentPlans.recordSubstitution(state:s,fixtureIndex:0,season:1,minute:Int.min,duration:Int.max,outgoing:1,incoming:0)},"labelled native checked subtraction overflow")
        try check(s.world.state["living"]?["development_plans"]?["0-0"] == plan,"overflow input immutable")
    }
    static func main() throws {
        guard CommandLine.arguments.count == 2 else { throw TestFailure.failed("Extracted directory required") }
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let contexts = try autoreleasepool { try validateContexts(root.appendingPathComponent("contexts.json")) }
        let urls = try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasPrefix("case-")}.sorted{$0.lastPathComponent < $1.lastPathComponent}
        try check(urls.count == 18,"declared complete cases")
        for url in urls { try autoreleasepool { try runCase(load(url),contexts) } }
        try adapterControls()
        print("PASS PlayerDevelopmentPlans018 \(checks) checks; 18 actual-source cases, complete worlds/views, explicit order/types/float bits, labelled native adapters")
    }
}
