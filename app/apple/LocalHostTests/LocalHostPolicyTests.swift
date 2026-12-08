import Foundation
import Darwin

final class MarkerGate:@unchecked Sendable {
    let started = DispatchSemaphore(value:0), release = DispatchSemaphore(value:0)
}
final class MemoryIdentity:LocalNativeIdentityStoring,@unchecked Sendable {
    private let mutex = NSLock()
    private var value:LocalNativeIdentityRecord?
    var gate:MarkerGate?, failAfterWrite = false, unavailable = false
    func read() throws -> LocalNativeIdentityRecord? {
        mutex.lock();defer{mutex.unlock()};if unavailable { throw LocalHostFailure.identityUnavailable };return value
    }
    func write(_ next:LocalNativeIdentityRecord,expected:LocalNativeIdentityRecord?) throws {
        let admittedGate = gate;admittedGate?.started.signal();admittedGate?.release.wait()
        mutex.lock();defer{mutex.unlock()}
        guard value == expected else { throw LocalHostFailure.identityOutcomeUnknown }
        value = next
        if failAfterWrite { failAfterWrite = false;throw LocalHostFailure.identityOutcomeUnknown }
    }
}
@main struct LocalHostPolicyTests {
    static var count = 0
    struct Failed:Error { let reason:String }
    static func check(_ value:Bool,_ reason:String) throws { count += 1;if !value { throw Failed(reason:reason) } }
    static func rejects(_ operation:() throws -> Void) throws { do {try operation()} catch {count += 1;return};throw Failed(reason:"expected rejection") }
    static func main() async throws {
        let official = LocalHostMode.official
        try check(try official.accountKey(userID:"provider-user-001") == "88eb6a988d9d3e52abc281b64095dd70b91d67fcbd0e26b388007b0374df101e","fixed official UTF8 namespace vector")
        try check(try official.accountKey(userID:"Provider-User-001") == "4691ef05307f8050a11cd34a54685245942a1895d1fb5d713ffc3f2fce0c65d9","case preserved, no identity normalization")
        try check(try official.websiteStoreID(draftScope:String(repeating:"0",count:64)).uuidString.lowercased() == "66860ba5-f61b-8df3-8873-25bcc7323084","stable WebKit customv8 vector0")
        try check(try official.websiteStoreID(draftScope:String(repeating:"1",count:64)).uuidString.lowercased() == "1612d7b0-acff-8856-9a43-44de782f0d2b","profile separated WebKit vector1")
        try rejects{_ = try official.accountKey(userID:"")};try rejects{_ = try official.accountKey(userID:"bad\nsubject")};try rejects{_ = try official.websiteStoreID(draftScope:"not a native genesis scope")}
        try check(official.badge == nil && official.simulatedUserID == nil,"official mode has no development identity")
        let activeTicket = LocalIdentityTicket(id:UUID())
        let active = try LocalNativeIdentityRecord(mode:.active,userID:"provider-user-001",transitionID:activeTicket.id)
        try check(try LocalNativeIdentityRecord(data:active.json.encoded()) == active,"marker exact roundtrip")
        try rejects{_ = try LocalNativeIdentityRecord(mode:.signedOut,userID:"not-nil",transitionID:UUID())}
        try rejects{_ = try LocalNativeIdentityRecord(mode:.active,userID:nil,transitionID:UUID())}
        try rejects{_ = try LocalNativeIdentityRecord(data:Data("{}".utf8))}
        let memory = MemoryIdentity(), authority = LocalIdentityAuthority(), worker = LocalNativeIdentityWorker(store:memory,authority:authority)
        let first = authority.begin(), gate = MarkerGate();memory.gate = gate
        let oldRecord = try LocalNativeIdentityRecord(mode:.active,userID:"provider-user-001",transitionID:first.id)
        let oldWrite = Task.detached { try await worker.write(oldRecord,expected:nil,ticket:first) }
        guard await Task.detached(operation: { gate.started.wait(timeout:.now()+5) == .success }).value else { throw Failed(reason:"worker did not admit first IO") }
        let signout = authority.begin()
        let close = Task {
            let actual = try await worker.read(ticket:signout)
            let tombstone = try LocalNativeIdentityRecord(mode:.signedOut,userID:nil,transitionID:signout.id)
            try await worker.write(tombstone,expected:actual,ticket:signout)
            return tombstone
        }
        memory.gate = nil;gate.release.signal()
        do {try await oldWrite.value;throw Failed(reason:"stale signin published")} catch LocalHostFailure.staleTransition {count += 1}
        let tombstone = try await close.value
        try check(try await worker.read(ticket:signout) == tombstone,"serialized later tombstone follows admitted old write")
        do {_ = try await worker.read(ticket:first);throw Failed(reason:"stale read exposed profile")} catch LocalHostFailure.staleTransition {count += 1}
        let current = authority.begin(), next = try LocalNativeIdentityRecord(mode:.active,userID:"provider-user-002",transitionID:current.id)
        memory.failAfterWrite = true
        do {try await worker.write(next,expected:tombstone,ticket:current);throw Failed(reason:"ambiguous write claimed success")} catch LocalHostFailure.identityOutcomeUnknown {count += 1}
        try check(try await worker.read(ticket:current) == next,"actual readback identifies original committed marker")
        memory.unavailable = true
        do {_ = try await worker.read(ticket:current);throw Failed(reason:"locked marker treated missing")} catch LocalHostFailure.identityUnavailable {count += 1}
        memory.unavailable = false
        let data = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        let manifest = try LocalRuleManifest(data:data)
        try check(!manifest.sourceHashes.isEmpty && manifest.binding.ruleManifestSHA256.count == 64,"actual Python-generated canonical manifest loads")
        var wrapper = try LocalJSONValue.decode(data).object!
        wrapper["sha256"] = .string(String(repeating:"0",count:64));try rejects{_ = try LocalRuleManifest(data:LocalJSONValue.object(wrapper).encoded())}
        var payload = try LocalJSONValue.decode(data)["payload"]!.object!
        payload["resources"] = .object(["world":.string(String(repeating:"0",count:64)),"countries":.string(LocalCountryCatalogue.sha256)])
        let badPayload = LocalJSONValue.object(payload)
        let rehashed = LocalJSONValue.object(["schema_version":.integer(1),"payload":badPayload,"sha256":.string(GameDataBundle.hash(try badPayload.encoded()))])
        try rejects{_ = try LocalRuleManifest(data:rehashed.encoded())}
        try rejects{_ = try LocalRuleManifest(data:Data("{}".utf8))}
        #if os(macOS)
        let absent = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-protected-mac-"+UUID().uuidString)
        try check(gaffer_open_protected(absent.path,O_CREAT|O_WRONLY,-1,S_IRUSR|S_IWUSR) == -1 && errno == ENOTSUP && !FileManager.default.fileExists(atPath:absent.path),"C shim non-iOS explicitly unsupported/no creation")
        #endif
        print("PASS Host011 identity/rule policy \(count) checks; injected marker store, not real Apple/Keychain/device protection")
    }
}
