import Foundation
import WebKit
import Security
import JavaScriptCore

final class LocalSignOutTestStore:LocalNativeIdentityStoring,@unchecked Sendable {
    enum Behavior {case normal,ignoreWrite,throwAfterWrite,unavailable,unavailableAfterWrite,unavailableFinalRead}
    private let mutex = NSLock(),behavior:Behavior
    private var value:LocalNativeIdentityRecord?,hasWritten = false
    private let afterWrite:()->Void
    init(_ value:LocalNativeIdentityRecord?,behavior:Behavior = .normal,afterWrite:@escaping()->Void = {}) {self.value = value;self.behavior = behavior;self.afterWrite = afterWrite}
    func peekForTest()->LocalNativeIdentityRecord? {mutex.lock();defer{mutex.unlock()};return value}
    func read()throws->LocalNativeIdentityRecord? {mutex.lock();defer{mutex.unlock()};if behavior == .unavailable || (behavior == .unavailableFinalRead && hasWritten) {throw LocalHostFailure.identityUnavailable};return value}
    func write(_ next:LocalNativeIdentityRecord,expected:LocalNativeIdentityRecord?)throws {
        mutex.lock();defer{mutex.unlock()};guard value == expected else {throw LocalHostFailure.identityOutcomeUnknown}
        if behavior == .ignoreWrite {return};value = next;hasWritten = true;afterWrite()
        if behavior == .unavailableAfterWrite {throw LocalHostFailure.identityUnavailable}
        if behavior == .throwAfterWrite {throw LocalHostFailure.identityOutcomeUnknown}
    }
}
final class LocalBootstrapNoClaims:LocalAccountClaimStore {
    func load(accountKey:String)throws->LocalAccountClaim? {throw LocalStoreFailure.claimUnavailable}
    func addInitializing(_ claim:LocalAccountClaim)throws {throw LocalStoreFailure.claimUnavailable}
    func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {throw LocalStoreFailure.claimUnavailable}
}
@MainActor final class LocalRecordingSchemeTask:NSObject,WKURLSchemeTask {
    let request:URLRequest
    var events = 0,finished = false,data = Data(),response:URLResponse?
    init(url:URL) {request = URLRequest(url:url)}
    func didReceive(_ response:URLResponse) {events += 1;self.response = response}
    func didReceive(_ data:Data) {events += 1;self.data.append(data)}
    func didFinish() {events += 1;finished = true}
    func didFailWithError(_ error:Error) {events += 1}
}
@main struct LocalBridgeTests {
    static var checks = 0
    struct Failure:Error {let reason:String}
    static func check(_ ok:Bool,_ reason:String)throws {checks += 1;if !ok {throw Failure(reason:reason)}}
    static func rejects(line:UInt = #line,_ body:()throws->Void)throws {do {try body()} catch {checks += 1;return};throw Failure(reason:"expected rejection at test source line \(line), check \(checks+1)")}
    static let binding = "native-test-document",epoch = "native-account-epoch",view = "native-view-epoch",career = "12345678-1234-1234-1234-123456789abc"
    static func request(_ action:String,_ extra:[String:LocalJSONValue] = [:],bootstrap:Bool = false)throws->LocalBridgeRequest {
        var v:[String:LocalJSONValue] = ["version":.integer(1),"binding":.string(binding),"action":.string(action)]
        if !bootstrap {v["expectedNativeAccountEpoch"] = .string(epoch);v["expectedViewEpoch"] = .string(view)}
        for(k,x)in extra {v[k] = x}
        return try LocalBridgeRequest(data:LocalJSONValue.object(v).encoded(maximumBytes:64*1024),binding:binding)
    }
    static func mapping(contract:URL,views:URL)throws {
        let data = try Data(contentsOf:contract)
        try check(GameDataBundle.hash(data) == "7a60402ea0cf27cdc938eb5cf7d60a36b213090783649d176481f8802137edc2","actual frozen R4 contract, not a recreated mapping")
        let schema = try LocalJSONValue.decode(data),matrix = schema["failureMapping"]!
        let capture = try LocalJSONValue.decode(Data(contentsOf:views))
        try check(capture["source_sha256"] == .string("f1c29931334f1873153fad52e02072ca0ea12e35e88861ece929622977e5b879"),"actual reviewed producer capture, no fabricated public values")
        func valid(_ reply:LocalControllerReply)throws {
            let envelope = reply.wireEnvelope,kind = envelope["kind"]!.string!,error = envelope["error"]!,code = error["code"]!,disposition = error["disposition"]!
            if kind == "unavailableRead" {try check(matrix[kind]?[disposition.string!]?.array?.contains(code) == true,"code/disposition exists in actual R3 unavailable matrix")}
            else {try check(matrix[kind]?["disposition"] == disposition && matrix[kind]?["codes"]?.array?.contains(code) == true,"code/disposition exists in actual R3 failure matrix")}
        }
        let actualActions = schema["actions"]!.array!,identities = schema["identityActions"]!.array!
        let mutating = Set(actualActions.filter{$0["mutates"] == .bool(true)}.map{$0["literal"]!.string!})
        try check(mutating == LocalBridgeFailurePolicy.mutatingActions,"native known-commit action set equals frozen R4")
        let actions = (actualActions+identities).map{$0["literal"]!.string!}+["unknownAction"]
        let sourceFailures:[LocalControllerReply] = [.outcomeUnknown,.rejectedBeforeAcceptance("invalidTerms"),.readUnavailable("corruptStore"),.recoveryUnavailable("recoveryFailed"),.snapshotUnavailable("projectionUnavailable"),.staleContext]
        for action in actions {
            for original in sourceFailures {
                let result = LocalBridgeFailurePolicy.conversionFailure(action:action,reply:original)
                try check(result.wireEnvelope == original.wireEnvelope,"conversion failure preserves original fixed error, including unknown acceptance")
                try valid(result)
            }
            for kind in ["library","snapshot","advice"] {
                guard let value = capture["views"]?[kind]?["reply"]?["value"] else {throw Failure(reason:"missing actual producer family")}
                let original:LocalControllerReply = kind == "library" ? .library(value) : kind == "snapshot" ? .snapshot(value) : .advice(value)
                let result = LocalBridgeFailurePolicy.conversionFailure(action:action,reply:original)
                let expected:LocalControllerReply = kind == "snapshot" && mutating.contains(action) ? .snapshotUnavailable("projectionUnavailable") : .readUnavailable("projectionUnavailable")
                try check(result.wireEnvelope == expected.wireEnvelope,"only actual successful mutating snapshot can claim known saved commit")
                try valid(result)
            }
        }
        let markerRead = LocalNativeConnection.markerTransitionFailure(LocalHostFailure.identityUnavailable)
        try check(markerRead.wireEnvelope == LocalControllerReply.readUnavailable("claimUnavailable").wireEnvelope,"unavailable native marker is not invalid nativeIdentityRequired/readUnavailable pair")
        try valid(markerRead)
        let markerUnknown = LocalNativeConnection.markerTransitionFailure(LocalHostFailure.identityOutcomeUnknown)
        try check(markerUnknown.wireEnvelope == LocalControllerReply.outcomeUnknown.wireEnvelope,"ambiguous marker write remains outcomeUnknown")
        try valid(markerUnknown)
        try valid(LocalNativeConnection.markerTransitionFailure(LocalHostFailure.staleTransition))
    }
    @MainActor static func markerPhase(contract:URL)async throws {
        let data = try Data(contentsOf:contract)
        try check(GameDataBundle.hash(data) == "7a60402ea0cf27cdc938eb5cf7d60a36b213090783649d176481f8802137edc2","actual R4 for marker-phase result pairs")
        let matrix = try LocalJSONValue.decode(data)["failureMapping"]!
        func valid(_ reply:LocalControllerReply)throws {
            let value = reply.wireEnvelope,kind = value["kind"]!.string!,code = value["error"]!["code"]!,disposition = value["error"]!["disposition"]!
            if kind == "unavailableRead" {try check(matrix[kind]?[disposition.string!]?.array?.contains(code) == true,"actual R3 read/context phase pair")}
            else {try check(matrix[kind]?["disposition"] == disposition && matrix[kind]?["codes"]?.array?.contains(code) == true,"actual R3 uncertain phase pair")}
        }
        let original = try LocalNativeIdentityRecord(mode:.active,userID:"native-original-user",transitionID:UUID())
        for behavior in [LocalSignOutTestStore.Behavior.normal,.unavailable,.unavailableAfterWrite,.unavailableFinalRead,.ignoreWrite,.throwAfterWrite] {
            let store = LocalSignOutTestStore(original,behavior:behavior),authority = LocalIdentityAuthority(),t = authority.begin()
            let worker = LocalNativeIdentityWorker(store:store,authority:authority)
            do {
                try await LocalSignOutCommit.persist(worker:worker,ticket:t)
                try check(behavior == .normal,"only exact verified tombstone may acknowledge signout")
                try check(store.peekForTest()?.mode == .signedOut && store.peekForTest()?.transitionID == t.id,"actual original tombstone state")
            } catch {
                if error is Failure {throw error};guard behavior != .normal else {throw error}
                let expected:LocalHostFailure = behavior == .unavailable ? .identityUnavailable : .identityOutcomeUnknown
                try check(error as? LocalHostFailure == expected,"initial read is distinct; every write/final-read ambiguity remains unknown")
                let reply = LocalNativeConnection.markerTransitionFailure(error);try valid(reply)
                try check(reply.wireEnvelope == (behavior == .unavailable ? LocalControllerReply.readUnavailable("claimUnavailable") : .outcomeUnknown).wireEnvelope,"no identityTransition acknowledgement after unverified tombstone")
                let changed = behavior == .unavailableAfterWrite || behavior == .unavailableFinalRead || behavior == .throwAfterWrite
                try check(changed ? store.peekForTest()?.mode == .signedOut : store.peekForTest() == original,"exact fake marker state preserved without clear/regrant")
            }
        }
        // Actual coordinator state machine, with only the native marker implementation substituted.
        for behavior in [LocalSignOutTestStore.Behavior.normal,.unavailable,.unavailableAfterWrite,.unavailableFinalRead,.ignoreWrite,.throwAfterWrite] {
            let store = LocalSignOutTestStore(original,behavior:behavior),connection = LocalNativeConnection(markerStore:store),scene = UUID()
            try check(connection.claimScene(scene),"actual coordinator scene admission")
            let result = await connection.signOut(scene:scene).value
            if behavior == .normal {
                try check(result == nil && connection.phase == .signedOut,"coordinator acknowledges only verified tombstone")
                try check(!connection.needsSignOutRepair && connection.canSignIn,"new sign-in permitted only after exact readback")
                try check(store.peekForTest()?.mode == .signedOut,"coordinator persisted actual tombstone")
            } else {
                guard let reply = result else {throw Failure(reason:"coordinator acknowledged failed tombstone")}
                try valid(reply)
                try check(connection.needsSignOutRepair && !connection.canSignIn,"unverified marker leaves barrier closed and blocks newer sign-in")
                try check(connection.phase == .unavailable("recoveryFailed") && connection.webView == nil,"failed transition cannot bind/publish another document")
                connection.sceneActive(scene)
                try check(connection.needsSignOutRepair && !connection.canSignIn,"foreground cannot bypass unresolved tombstone with cached restore")
            }
        }
        let authority = LocalIdentityAuthority(),t = authority.begin()
        let staleAfter = LocalSignOutTestStore(original,afterWrite:{_ = authority.begin()}),worker = LocalNativeIdentityWorker(store:staleAfter,authority:authority)
        do {try await LocalSignOutCommit.persist(worker:worker,ticket:t);throw Failure(reason:"stale-after-write acknowledged")}
        catch LocalHostFailure.staleTransition {checks += 1;try valid(.staleContext)}
        try check(staleAfter.peekForTest()?.mode == .signedOut,"admitted write may persist but stale ticket never acknowledges")
        let staleBefore = authority.begin();_ = authority.begin()
        let untouched = LocalSignOutTestStore(original),staleWorker = LocalNativeIdentityWorker(store:untouched,authority:authority)
        do {try await LocalSignOutCommit.persist(worker:staleWorker,ticket:staleBefore);throw Failure(reason:"stale-before-write acknowledged")}
        catch LocalHostFailure.staleTransition {checks += 1}
        try check(untouched.peekForTest() == original,"stale-before-read leaves original marker")
        let active = try LocalNativeIdentityRecord(mode:.active,userID:"native-signed-in-user",transitionID:UUID())
        var read = false
        try LocalIdentityWriteVerification.perform(next:active,attempt:{errSecSuccess},readBack:{read = true;return active})
        try check(read,"shared sign-in write verifies actual exact active record")
        for behavior in 0..<4 {
            var attempted = false
            do {
                try LocalIdentityWriteVerification.perform(next:active,attempt:{attempted = true;return behavior == 3 ? errSecInteractionNotAllowed : errSecSuccess},readBack:{
                    if behavior == 0 {throw LocalHostFailure.identityUnavailable}
                    if behavior == 1 {throw LocalHostFailure.corruptIdentity}
                    return original
                })
                throw Failure(reason:"unverified shared sign-in write acknowledged")
            } catch LocalHostFailure.identityOutcomeUnknown {try check(attempted,"every post-SecItem verification/status failure is unknown");try valid(.outcomeUnknown)}
        }
    }
    @MainActor static func bootstrap(exportOnly:Bool)throws {
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1])),catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-bootstrap-test-"+UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:directory)}
        let store = try LocalGameStore(root:directory,accountKey:String(repeating:"f",count:64),claims:LocalBootstrapNoClaims())
        let game = LocalGameController(store:store,bundle:bundle,catalogue:catalogue,binding:try LocalRuleBinding(ruleManifestSHA256:String(repeating:"b",count:64)))
        let bridge = LocalGameWebBridge(controller:game,resolver:try LocalSetupResolver(bundle:bundle,catalogue:catalogue),origin:game.context.current(),current:{true},signOut:{.staleContext})
        let source = bridge.injection.source // Actual production WKUserScript producer, not a copied JS template.
        if exportOnly {try Data(source.utf8).write(to:URL(fileURLWithPath:CommandLine.arguments[6]));print("EXPORTED actual native WK bootstrap source");return}
        guard let vm = JSContext() else {throw Failure(reason:"JavaScriptCore unavailable")}
        vm.evaluateScript("globalThis.window=globalThis;var sent=[];var blocked=0;var navigator={sendBeacon:()=>true};var document={addEventListener:()=>{}};function XMLHttpRequest(){};var webkit={messageHandlers:{gafferLocal:{postMessage:(v)=>{sent.push(v);return Promise.resolve(undefined)}},gafferLocalBlocked:{postMessage:()=>{blocked++}}}};")
        vm.evaluateScript(source)
        try check(vm.exception == nil,"actual native injection executes in JavaScriptCore")
        func js(_ expression:String)throws->Bool {let value=vm.evaluateScript(expression);guard vm.exception == nil,let value=value else {throw Failure(reason:"bootstrap JS exception")};return value.toBool()}
        try check(try js("gafferLocal.version===1 && typeof gafferLocal.request==='function'"),"actual frozen native API publishes fixed version1")
        try check(try js("Object.isFrozen(gafferLocal)&&!Object.getOwnPropertyDescriptor(window,'gafferLocal').writable&&!Object.getOwnPropertyDescriptor(window,'gafferLocal').configurable"),"API/global immutable")
        try check(try js("(()=>{const a=gafferLocal;gafferLocal.version=9;window.gafferLocal={version:9};return window.gafferLocal===a&&a.version===1})()"),"caller cannot replace global or version")
        vm.setObject(bridge.binding,forKeyedSubscript:"expectedNativeBinding" as NSString)
        try check(try js("(()=>{const input={action:'localLibrary'};gafferLocal.request(input);return sent.length===1&&sent[0].version===1&&sent[0].binding===expectedNativeBinding&&sent[0].action==='localLibrary'&&!('version' in input)&&!('binding' in input)})()"),"native body version/binding fixed; caller object unchanged")
        try check(try js("(()=>{for(const x of [null,[],{action:'localLibrary',version:1},{action:'localLibrary',binding:'caller'},Object.create({version:1})])gafferLocal.request(x).catch(()=>{});return sent.length===1})()"),"invalid/caller-supplied transport fields never dispatched")
        try check(try js("(()=>{window.fetch('https://blocked.invalid').catch(()=>{});try{new XMLHttpRequest().open('GET','https://blocked.invalid')}catch{};return blocked===2&&sent.length===1})()"),"actual injected network guards execute without contacting network")
        let body = try JSONSerialization.jsonObject(with:Data(vm.evaluateScript("JSON.stringify(sent[0])")!.toString().utf8))
        let parsed = try LocalBridgeRequest(body:body,binding:bridge.binding)
        try check(parsed.action == "localLibrary" && parsed.origin == nil,"native actual body passes unchanged strict bootstrap parser")
    }
    static func nextParsing() throws {
        let bundle=try GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1])),catalogue=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:CommandLine.arguments[2])),resolver=try LocalSetupResolver(bundle:bundle,catalogue:catalogue)
        let selection:LocalJSONValue = .object(["starting":.array((0..<11).map{.integer(Int64($0))}),"bench":.array((11..<16).map{.integer(Int64($0))}),"formation":.string("4-4-2-standard"),"mentality":.string("balanced"),"tactics":.object(LocalWorldClubRules.tactics.mapValues(LocalJSONValue.string)),"individual_tactics":.object([:]),"planned_substitutions":.array([])])
        var fields:[String:LocalJSONValue] = ["careerID":.string(career),"expectedAccountRevision":.integer(1),"selection":selection,"playbackMode":.string("full"),"fixtureIndex":.integer(-3)]
        for index in [-3,-2,-1] {
            for mode in LocalPlaybackMode.allCases {
                fields["fixtureIndex"] = .integer(Int64(index));fields["playbackMode"] = .string(mode.rawValue)
                if case let .playNext(actual,_,actualMode) = try request("playLocalNextFriendly",fields).gameAction(resolver:resolver) {try check(actual==index && actualMode==mode,"new action index/mode strict decode")} else {throw Failure(reason:"new literal decoded as old action")}
                try rejects{_ = try request("playLocalFirstFriendly",fields)}
            }
        }
        fields["playbackMode"] = .string("full")
        for bad:LocalJSONValue in [.integer(-4),.integer(0),.integer(1),.bool(true),.string("-3"),.number(-2.5),.null] {fields["fixtureIndex"] = bad;try rejects{_ = try request("playLocalNextFriendly",fields)}}
        fields["fixtureIndex"] = .integer(-3)
        for key in ["seed","accountID","operationID","path","sourceMatchOperationID"] {var bad=fields;bad[key] = .string("forbidden");try rejects{_ = try request("playLocalNextFriendly",bad)}}
        var missing=fields;missing.removeValue(forKey:"fixtureIndex");try rejects{_ = try request("playLocalNextFriendly",missing)}
        try rejects{_ = try request("playLocalNextFriendly",fields,bootstrap:true)}
    }
    @MainActor static func main()async throws {
        if CommandLine.arguments[5] == "next" {
            try nextParsing();try mapping(contract:URL(fileURLWithPath:CommandLine.arguments[3]),views:URL(fileURLWithPath:CommandLine.arguments[4]))
            print("PASS LocalBridge next-action/parser/R4-disposition \(checks) controls");return
        }
        if ["export-bootstrap","bootstrap"].contains(CommandLine.arguments[5]) {let exportOnly = CommandLine.arguments[5] == "export-bootstrap";try bootstrap(exportOnly:exportOnly);if !exportOnly {print("PASS LocalBridge bootstrap \(checks) actual JavaScriptCore controls")};return}
        if CommandLine.arguments[5] == "marker" {
            try await markerPhase(contract:URL(fileURLWithPath:CommandLine.arguments[3]));print("PASS LocalBridge marker-phase \(checks) controls; no real Keychain/provider IO");return
        }
        try mapping(contract:URL(fileURLWithPath:CommandLine.arguments[3]),views:URL(fileURLWithPath:CommandLine.arguments[4]))
        if CommandLine.arguments[5] == "mapping" {print("PASS LocalBridge mapping \(checks) actual-R3/action/failure controls; actual producer values only");return}
        try await markerPhase(contract:URL(fileURLWithPath:CommandLine.arguments[3]))
        try bootstrap(exportOnly:false)
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1])),countries = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        let resolver = try LocalSetupResolver(bundle:bundle,catalogue:countries)
        try check(try request("localLibrary",bootstrap:true).origin == nil,"bootstrap is an explicit unbound library read")
        let raw:[String:Any] = ["version":1,"binding":binding,"action":"localLibrary"]
        _ = try LocalBridgeRequest(body:raw,binding:binding);checks += 1
        var large = raw;large["padding"] = String(repeating:"x",count:1_000_000);try rejects{_ = try LocalBridgeRequest(body:large,binding:binding)}
        large = raw;large["array"] = Array(repeating:0,count:129);try rejects{_ = try LocalBridgeRequest(body:large,binding:binding)}
        var nested:Any = "leaf";for _ in 0..<18 {nested = [nested]};large = raw;large["deep"] = nested;try rejects{_ = try LocalBridgeRequest(body:large,binding:binding)}
        for (reply,code) in [(LocalControllerReply.readUnavailable("corruptStore"),"corruptStore"),(.readUnavailable("protectedDataUnavailable"),"protectedDataUnavailable"),(.outcomeUnknown,"persistenceUnknown"),(.recoveryUnavailable("recoveryFailed"),"recoveryFailed"),(.snapshotUnavailable("projectionUnavailable"),"projectionUnavailable")] {
            try check(LocalNativeConnection.coreFailureCode(reply) == code,"valid native identity retains actual local failure category, not new-signin advice")
        }

        try rejects{_ = try request("resumeLocalCareer",bootstrap:true)}
        try rejects{_ = try request("localLibrary",["version":.bool(true)])}
        try rejects{_ = try request("localLibrary",["binding":.string("other-document")])}
        try rejects{_ = try request("localLibrary",["expectedViewEpoch":.null])}
        try rejects{_ = try request("localLibrary",["expectedNativeAccountEpoch":.string(String(repeating:"x",count:129))])}
        for literal in ["secureUUID","beginFirstFriendly","beginFirstLeague","POST","read","refreshSession"] {try rejects{_ = try request(literal)}}
        for key in ["operationID","sourceMatchOperationID","seed","accountID","path","url","credential","manualName"] {try rejects{_ = try request("localLibrary",[key:.string("forbidden")])}}
        let ordinary:[String:LocalJSONValue] = ["careerID":.string(career),"expectedAccountRevision":.integer(1)]
        for action in ["processLocalWeekly","acknowledgeLocalWeekly","keepLocalOffersOpen","saveLocalCareer"] {
            let r = try request(action,ordinary);try check(r.careerID == career && r.revision == 1,"native owned handle and revision retained")
            _ = try r.gameAction(resolver:resolver)
            for key in ordinary.keys {var bad = ordinary;bad.removeValue(forKey:key);try rejects{_ = try request(action,bad)}}
        }
        for bad in [LocalJSONValue.bool(true),.integer(0),.integer(-1),.integer(9_007_199_254_740_992),.number(1.5)] {var d = ordinary;d["expectedAccountRevision"] = bad;try rejects{_ = try request("saveLocalCareer",d)}}
        var wrong = ordinary;wrong["careerID"] = .integer(3);try rejects{_ = try request("saveLocalCareer",wrong)}
        wrong["careerID"] = .string(career.uppercased());try rejects{_ = try request("saveLocalCareer",wrong)}
        for action in ["signLocalTrialist","retainLocalTrialist","releaseLocalTrialist"] {
            var d = ordinary;d["trialistKey"] = .string("trial-A_1.2");_ = try request(action,d).gameAction(resolver:resolver)
            for bad in ["bad key","bad/key",String(repeating:"x",count:51),"é"] {d["trialistKey"] = .string(bad);try rejects{_ = try request(action,d)}}
        }
        var terms = ordinary;terms.merge(["selectionKey":.integer(3),"weeklyWageMinorUnits":.integer(100),"years":.integer(1),"signingFeeMinorUnits":.integer(0)]){_,b in b}
        _ = try request("renewLocalExpiredPlayer",terms).gameAction(resolver:resolver)
        terms["years"] = .integer(6);try rejects{_ = try request("renewLocalExpiredPlayer",terms)}
        try check(try request("nativeSignIn",bootstrap:true).origin == nil,"official identity request cannot carry account selectors")
        _ = try request("nativeSignOut")
        try rejects{_ = try request("nativeSignIn")}
        let load = try request("loadLocalCareer",["ownedCareerID":.string(career),"expectedAccountRevision":.integer(1)])
        try check(load.careerID == career,"only exact owned handle in explicit Load")
        _ = try request("finishLocalPendingAction",["expectedAccountRevision":.integer(1)])
        try rejects{_ = try request("finishLocalPendingAction",ordinary)}
        var advice = ordinary;advice["formation"] = .string("4-4-2-standard");_ = try request("localTeamAdvice",advice)
        advice["formation"] = .string("unsupported");try rejects{_ = try request("localTeamAdvice",advice)}
        var save = ordinary;save["manualName"] = .string("ignored slot");try rejects{_ = try request("saveLocalCareer",save)}
        var release = ordinary;release["selectionKey"] = .integer(0);_ = try request("releaseLocalExpiredPlayer",release).gameAction(resolver:resolver)
        var selected:[String:LocalJSONValue] = ["starting":.array((0..<11).map{.integer(Int64($0))}),"bench":.array((11..<16).map{.integer(Int64($0))}),"formation":.string("4-4-2-standard"),"mentality":.string("balanced"),"tactics":.object(LocalWorldClubRules.tactics.mapValues(LocalJSONValue.string)),"individual_tactics":.object([:]),"planned_substitutions":.array([])]
        var play = ordinary;play["selection"] = .object(selected)
        for mode in ["full","key-actions","critical-only","instant"] {play["playbackMode"] = .string(mode);_ = try request("playLocalFirstFriendly",play).gameAction(resolver:resolver);checks += 1}
        var next = play
        for index in [-3,-2,-1] {
            next["fixtureIndex"] = .integer(Int64(index));next["playbackMode"] = .string("full")
            let action = try request("playLocalNextFriendly",next).gameAction(resolver:resolver)
            if case let .playNext(actual,_,_) = action {try check(actual == index,"bounded native next action")} else {throw Failure(reason:"wrong next action")}
            try rejects{_ = try request("playLocalFirstFriendly",next)}
        }
        for bad:LocalJSONValue in [.integer(-4),.integer(0),.integer(1),.bool(true),.string("-3"),.number(-2.5),.null] {
            next["fixtureIndex"] = bad;try rejects{_ = try request("playLocalNextFriendly",next)}
        }
        next.removeValue(forKey:"fixtureIndex");try rejects{_ = try request("playLocalNextFriendly",next)}
        play["playbackMode"] = .string("unsupported");try rejects{_ = try request("playLocalFirstFriendly",play)}
        play["playbackMode"] = .string("full")
        var badSelection = selected;badSelection["starting"] = .array(Array(repeating:.integer(0),count:11));play["selection"] = .object(badSelection);try rejects{_ = try request("playLocalFirstFriendly",play)}
        badSelection = selected;var tactics = LocalWorldClubRules.tactics;tactics["aggression"] = "get-stuck-in";badSelection["tactics"] = .object(tactics.mapValues(LocalJSONValue.string));play["selection"] = .object(badSelection);try rejects{_ = try request("playLocalFirstFriendly",play)}
        badSelection = selected;badSelection["individual_tactics"] = .object(["99":.object([:])]);play["selection"] = .object(badSelection);try rejects{_ = try request("playLocalFirstFriendly",play)}
        badSelection = selected;badSelection["seed"] = .integer(7);play["selection"] = .object(badSelection);try rejects{_ = try request("playLocalFirstFriendly",play)}
        var plan:[String:LocalJSONValue] = ["outgoing_player_key":.integer(0),"incoming_player_key":.integer(11),"earliest_minute":.integer(60)]
        selected["planned_substitutions"] = .array([.object(plan)]);play["selection"] = .object(selected);_ = try request("playLocalFirstFriendly",play).gameAction(resolver:resolver);checks += 1
        plan["new_slot_index"] = .integer(11);selected["planned_substitutions"] = .array([.object(plan)]);play["selection"] = .object(selected);try rejects{_ = try request("playLocalFirstFriendly",play)}
        plan.removeValue(forKey:"new_slot_index");plan["unknown"] = .bool(true);selected["planned_substitutions"] = .array([.object(plan)]);play["selection"] = .object(selected);try rejects{_ = try request("playLocalFirstFriendly",play)}
        try rejects{_ = try LocalBridgeRequest(data:Data(repeating:32,count:32769),binding:binding)}
        let connection = LocalNativeConnection(),sceneA = UUID(),sceneB = UUID()
        try check(connection.claimScene(sceneA),"first native scene owns coordinator")
        try check(!connection.claimScene(sceneB),"second scene cannot create parallel bound game")
        connection.releaseScene(sceneB);try check(connection.ownerScene == sceneA,"nonowner cannot detach owner's game")
        connection.releaseScene(sceneA);try check(connection.ownerScene == nil,"owner release revokes before transfer")
        try check(connection.claimScene(sceneB),"subsequent scene can own only after release")
        let england = countries.countries.first{$0.code == "ENG"}!,europe = countries.countries.first{$0.code == "EUR"}!
        let eng = LocalSnapshotAssembler.countryOptionID(england),eur = LocalSnapshotAssembler.countryOptionID(europe)
        var count = 0
        for division in GameDataBundle.divisionOrder {for entry in bundle.value["clubs"]![division]!.array! {
            let source = entry.string!,row = bundle.value["club_metadata"]![source]!,label = row["admin_name"]?.string ?? source
            let country = row["country"]!.string!,countryID = country == "England" ? eng : eur
            let id = GameDataBundle.hash(Data(("local-club:v1|"+GameDataBundle.sha256+"|"+source).utf8))
            let actual = try resolver.resolve(clubID:id,countryID:countryID,customName:nil)
            try check(actual.club == label && actual.country == country,"actual emitted option resolves exact native factory display name/country")
            try rejects{_ = try resolver.resolve(clubID:id,countryID:countryID == eng ? eur : eng,customName:nil)}
            try rejects{_ = try resolver.resolve(clubID:id,countryID:countryID,customName:"ignored")};count += 1
        }}
        try check(count == 80,"all actual playable catalogue rows resolved")
        let custom = try resolver.resolve(clubID:"custom",countryID:eng,customName:"Local Native Test Club");try check(custom.club == "Local Native Test Club","custom fallback remains real new club name")
        let create:[String:LocalJSONValue] = ["expectedAccountRevision":.integer(1),"careerName":.string("Actual local career"),"clubOptionID":.string("custom"),"countryOptionID":.string(eng),"customClubName":.string("Local Native Test Club")]
        _ = try request("createLocalCareer",create).gameAction(resolver:resolver);checks += 1
        var badCreate = create;badCreate.removeValue(forKey:"customClubName");try rejects{_ = try request("createLocalCareer",badCreate).gameAction(resolver:resolver)}
        badCreate = create;badCreate["careerName"] = .string(String(repeating:"x",count:129));try rejects{_ = try request("createLocalCareer",badCreate)}
        badCreate = create;badCreate["seed"] = .integer(99);try rejects{_ = try request("createLocalCareer",badCreate)}

        for name in [nil,"",String(repeating:"x",count:129),bundle.value["clubs"]![GameDataBundle.divisionOrder[0]]!.array![0].string] {try rejects{_ = try resolver.resolve(clubID:"custom",countryID:eng,customName:name)}}
        try rejects{_ = try resolver.resolve(clubID:"not-owned",countryID:eng,customName:nil)}
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("local-bridge-policy-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true);defer{try? FileManager.default.removeItem(at:root)}
        let outside = URL(fileURLWithPath:root.path+"-outside",isDirectory:true)
        try FileManager.default.createDirectory(at:outside,withIntermediateDirectories:false);defer{try? FileManager.default.removeItem(at:outside)}
        try Data("outside fixture".utf8).write(to:outside.appendingPathComponent("secret"))
        try FileManager.default.createSymbolicLink(at:root.appendingPathComponent("escape"),withDestinationURL:outside)
        try check(try LocalBundledResourcePolicy.file(for:URL(string:"gaffer://app/assets/main.js")!,root:root).path == root.appendingPathComponent("assets/main.js").path,"same bundled asset path")
        for url in ["https://app/index.html","gaffer://other/index.html","gaffer://user@app/index.html","gaffer://app:80/index.html","gaffer://app/index.html?proxy=https://remote","gaffer://app/%2e%2e/private","gaffer://app/%252e%252e/private","gaffer://app/escape/secret","gaffer://app/assets%5c..%5csecret"] {try rejects{_ = try LocalBundledResourcePolicy.file(for:URL(string:url)!,root:root)}}
        try check(LocalBundledResourcePolicy.trustedDocument(URL(string:"gaffer://app/index.html#team")),"hash route is presentation only")
        try check(!LocalBundledResourcePolicy.trustedDocument(URL(string:"gaffer://app/other.html")),"other document cannot bind")
        let active = try LocalNativeIdentityRecord(mode:.active,userID:"native-original-user",transitionID:UUID())
        for behavior in [LocalSignOutTestStore.Behavior.normal,.ignoreWrite,.throwAfterWrite,.unavailable] {
            let store = LocalSignOutTestStore(active,behavior:behavior),authority = LocalIdentityAuthority(),t = authority.begin()
            let worker = LocalNativeIdentityWorker(store:store,authority:authority)
            do {
                try await LocalSignOutCommit.persist(worker:worker,ticket:t)
                guard behavior == .normal else {throw Failure(reason:"failed marker transition acknowledged")}
                try check(try store.read() == LocalNativeIdentityRecord(mode:.signedOut,userID:nil,transitionID:t.id),"success only after actual exact tombstone readback")
            } catch {
                if error is Failure {throw error};guard behavior != .normal else {throw error};checks += 1
                if behavior == .throwAfterWrite {try check(try store.read()?.mode == .signedOut,"post-write fault remains uncertain despite actual tombstone")}
                if behavior == .ignoreWrite {try check(try store.read() == active,"nonpersisted tombstone cannot acknowledge signout")}
            }
        }
        let staleStore = LocalSignOutTestStore(active),authority = LocalIdentityAuthority(),old = authority.begin(),worker = LocalNativeIdentityWorker(store:staleStore,authority:authority)
        _ = authority.begin()
        do {try await LocalSignOutCommit.persist(worker:worker,ticket:old);throw Failure(reason:"stale signout acknowledged")} catch LocalHostFailure.staleTransition {checks += 1}
        try check(try staleStore.read() == active,"stale signout cannot overwrite newer transition")
        let prepared = try await LocalPreparedBridgeReply.prepare(.outcomeUnknown)
        try check(prepared.preparedOffMain,"JSON encoding and Foundation conversion off MainActor")
        try check((prepared.object as? [String:Any])?["kind"] as? String == "outcomeUnknown","actual production fixed envelope preserved")
        var finalCheck = false
        let staleReply = try await LocalPreparedBridgeReply.prepareForDelivery(.outcomeUnknown,current:{finalCheck = true;return false})
        try check(finalCheck && staleReply == nil,"original-context check after asynchronous conversion suppresses stale payload")
        try Data("<!doctype html><html><head></head><body>resource test</body></html>".utf8).write(to:root.appendingPathComponent("index.html"))
        let scheme = try LocalBundledGame(root:root),normalTask = LocalRecordingSchemeTask(url:LocalBundledResourcePolicy.document)
        await scheme.begin(normalTask).value
        try check(normalTask.finished && normalTask.events == 3,"resource bytes prepared on worker before ordered callbacks")
        try check(String(data:normalTask.data,encoding:.utf8)?.contains("connect-src 'none'") == true,"actual resource loader inserts no-network CSP")
        let stoppedTask = LocalRecordingSchemeTask(url:LocalBundledResourcePolicy.document),work = scheme.begin(stoppedTask)
        scheme.cancel(stoppedTask);await work.value
        try check(stoppedTask.events == 0,"stopped scheme task receives no later callbacks")
        print("PASS LocalBridge \(checks) strict parser/setup/resource controls; no WK/provider/app acceptance")
    }
}
