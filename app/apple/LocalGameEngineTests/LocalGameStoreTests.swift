import Foundation
import Darwin

// Durable injected claim implementation for process tests, NOT a claim of actual Keychain acceptance.
final class StoreTestClaims: LocalAccountClaimStore {
    let root: URL
    var failAdd = false, failReplace = false
    init(_ root: URL) throws { self.root = root.appendingPathComponent("test-claims"); try FileManager.default.createDirectory(at:self.root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]) }
    func path(_ key: String) -> URL { root.appendingPathComponent(key+".json") }
    func load(accountKey: String) throws -> LocalAccountClaim? { guard FileManager.default.fileExists(atPath:path(accountKey).path) else { return nil }; return try LocalAccountClaim(data:Data(contentsOf:path(accountKey))) }
    func addInitializing(_ claim: LocalAccountClaim) throws { guard !failAdd, try load(accountKey:claim.accountKey) == nil else { throw LocalStoreFailure.claimUnavailable }; try write(claim) }
    func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws { guard !failReplace, try load(accountKey:expected.accountKey) == expected else { throw LocalStoreFailure.claimUnavailable }; try write(next) }
    func write(_ c: LocalAccountClaim) throws { try c.json.encoded(maximumBytes:4096).write(to:path(c.accountKey),options:.atomic); try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:path(c.accountKey).path) }
}

@main struct LocalGameStoreTests {
    static var checks = 0, crashes = 0, races = 0
    static let account = String(repeating:"a",count:64), career = "11111111-1111-4111-8111-111111111111"
    enum Failure: Error { case failed(String), injected }
    static func check(_ value: @autoclosure () throws -> Bool, _ label: String) throws { guard try value() else { throw Failure.failed(label) }; checks += 1 }
    static func rejects(_ label: String, _ work: () throws -> Void) throws { do { try work() } catch { checks += 1; return }; throw Failure.failed("accepted "+label) }
    static func directory() throws -> URL { let root = FileManager.default.temporaryDirectory.appendingPathComponent("gaffer-local-store-test-"+UUID().uuidString); try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]); return root }
    static func tinyWorld() throws -> LocalWorldState { try LocalWorldState(state:.object(["human_club_key":.integer(0),"clubs":.array([.object(["name":.string("Storage-only control")])]),"calendar":.object(["season":.integer(1),"week":.integer(1)]),"private_unknown":.integer(Int64.min)])) }
    static func tinyRecord(id: String = career) throws -> LocalCareerRecord { try LocalCareerRecord(careerID:id,name:"Storage control",world:tinyWorld()) }
    static func store(_ root: URL, claims: StoreTestClaims? = nil, fault: @escaping (LocalStoreFaultPoint) throws -> Void = {_ in}) throws -> LocalGameStore { try LocalGameStore(root:root,accountKey:account,claims:claims ?? StoreTestClaims(root),fault:fault) }
    @discardableResult static func setup(_ root: URL) throws -> LocalGameStore {
        let s = try store(root); let opened = try s.openAccount(); let p = try s.reserve(action:.createCareer,careerID:career,expectedRevision:opened.revision,input:.object(["test_storage_only":.bool(true)])); try s.stage(tinyRecord(),for:p); _ = try s.finish(p); return s
    }
    static func headURL(_ root: URL) -> URL { root.appendingPathComponent(account).appendingPathComponent("account.json") }
    static func write(_ data: Data, to path: URL) throws { try data.write(to:path,options:.atomic); try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:path.path) }
    static func launch(_ mode: String, root: URL, id: String = career, revision: Int64, point: LocalStoreFaultPoint? = nil) throws -> Process {
        let p = Process(); p.executableURL = URL(fileURLWithPath:CommandLine.arguments[0]); p.arguments = ["--child",mode,root.path,account,id,String(revision),point?.rawValue ?? "-"]; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice; try p.run(); return p
    }
    static func child() throws {
        let a = CommandLine.arguments, mode = a[2], root = URL(fileURLWithPath:a[3]), id = a[5], revision = Int64(a[6])!, point = LocalStoreFaultPoint(rawValue:a[7])
        let s = try store(root,fault:{ hit in if hit == point { kill(getpid(),SIGKILL); fatalError("SIGKILL did not terminate child") } })
        switch mode {
        case "hold":
            let files = try LocalGameFiles(root:root,accountKey:account,fault:{_ in})
            try files.locked { try Data("ready".utf8).write(to:root.appendingPathComponent("held.ready")); while true { pause() } }
        case "initialize":_ = try s.openAccount()
        case "load":_ = try s.loadCareer(id,expectedRevision:revision)
        case "create":_ = try s.reserve(action:.createCareer,careerID:id,expectedRevision:revision,input:.object(["test_storage_only":.string(id)]))
        case "reserve":_ = try s.reserve(action:.playFirstFriendly,careerID:id,expectedRevision:revision,input:.object(["test_storage_only":.string("fixed-original")]))
        case "stage":let p = try s.pendingWork()!; try s.stage(p.source!,for:p.command)
        case "finish":_ = try s.finish(s.pendingWork()!.command)
        default:throw Failure.failed("unknown child mode")
        }
    }
    static func main() {
        if CommandLine.arguments.dropFirst().first == "--child" {
            do { try child(); exit(0) } catch LocalStoreFailure.busy { exit(20) } catch LocalStoreFailure.staleRevision { exit(20) } catch LocalStoreFailure.pendingCommand { exit(20) } catch { exit(1) }
        }
        do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) }
    }
    static func nextActionControls() throws {
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)}
        let s=try setup(root),before=try s.captureCurrent(),record=try tinyRecord(),bytes=try Data(contentsOf:headURL(root))
        let input=LocalJSONValue.object(["storage_only_original":.string("next-action-control"),"fixtureIndex":.integer(-3)])
        let prepared=try s.preflight(capture:before,action:.playNextFriendly,careerID:career,input:input,result:record)
        try rejects("new action admission denied before reserve") {_ = try s.reservePrepared(prepared,authorize:{throw Failure.injected})}
        try check(Data(contentsOf:headURL(root))==bytes,"denied new action leaves exact old head")
        _ = try s.reservePrepared(prepared,authorize:{})
        let pending=try s.pendingWork()!
        try check(pending.command.action == .playNextFriendly && pending.command.input==input,"new raw action/original negative index persist")
        try check(LocalPendingCommand(json:pending.command.json)==pending.command,"new action strict command decode roundtrip")
        try rejects("competing preparation cannot reserve same source") {_ = try s.reservePrepared(prepared,authorize:{})}
        let interrupted=try store(root,fault:{if $0 == .afterCandidateWrite {throw Failure.injected}})
        try rejects("new action candidate lost acknowledgement") {try interrupted.stagePrepared(prepared,authorize:{})}
        let fresh=try store(root),captured=try fresh.captureCurrent()
        try check(captured.account.pending==pending.command && captured.stagedRecord==record,"new action restart retains exact input/source/result")
        let recovery=try fresh.preflightRecovery(capture:captured,result:record)
        try fresh.stagePrepared(recovery,authorize:{});let completed=try fresh.finish(recovery.command)
        try check(completed.balance==500 && completed.ledger.count==1 && fresh.pendingWork()==nil,"new action/recovery no debit or regrant")
        try check(fresh.resumeCurrent()==record,"storage-only candidate bytes preserved")
        try rejects("duplicate new action completion") {_ = try fresh.finish(recovery.command)}
        let stable=try Data(contentsOf:headURL(root))
        try rejects("new action oversized pending rejected before reserve") {_ = try fresh.preflight(capture:fresh.captureCurrent(),action:.playNextFriendly,careerID:career,input:.object(["large":.string(String(repeating:"x",count:LocalCareerRecord.detailLimit))]),result:record)}
        try check(Data(contentsOf:headURL(root))==stable,"new action size rejection leaves readable old head")
    }
    static func run() throws {
        if CommandLine.arguments.last == "--next-action-only" {try nextActionControls();print("PASS \(checks) additive next-action storage/preflight/original-recovery controls; storage-only records, not domain acceptance");return}
        if CommandLine.arguments.last == "--metadata-only" { try metadataControls(); print("PASS \(checks) focused candidate metadata prewrite/read controls"); return }
        if CommandLine.arguments.last == "--namespace-lock-only" { try namespaceAndLock(); print("PASS \(checks) focused actual second-account/held-lock controls; \(crashes) held-lock SIGKILL"); return }
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }
        let claims = try StoreTestClaims(root), s = try store(root,claims:claims)
        try rejects("library never grants as fallback") { _ = try s.library() }
        let opened = try s.openAccount(); try check(opened.balance == 500 && opened.ledger.count == 1 && opened.revision == 1,"new account500 once")
        try check(s.openAccount().ledger == opened.ledger,"reopen no regrant")
        let bundle = try GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1])), catalogue = try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        let world = try LocalWorldFactory(bundle:bundle).create(baseSeed:10812,humanClubName:"Offline Store FC")
        let initial = try LocalCareerRecord(careerID:career,name:"Actual native generated career",world:world)
        let create = try s.reserve(action:.createCareer,careerID:career,expectedRevision:1,input:.object(["base_seed":.integer(10812),"club":.string("Offline Store FC"),"country":.string("England")]))
        try check(s.library().balance == 500 && s.library().pending == create,"reservation no debit")
        try rejects("pending blocks duplicate create") { _ = try s.reserve(action:.createCareer,careerID:career,expectedRevision:1,input:.object([:])) }
        try check(s.stagedResult(for:create) == nil,"no automatic candidate generation")
        try s.stage(initial,for:create); let created = try s.finish(create)
        try check(created.balance == 500 && created.currentCareerID == career,"creation free and current")
        try check(s.resumeCurrent() == initial,"initial complete world roundtrip")
        let command = try s.reserve(action:.playFirstFriendly,careerID:career,expectedRevision:created.revision,input:.object(["native_default_selection":.bool(true),"mode":.string("full")]))
        let original = try s.pendingWork()!; try check(original.command == command && original.source == initial,"persisted original input/source")
        let played = try LocalFirstFriendly.play(world:original.source!.world,catalogue:catalogue)
        let record = try LocalCareerRecord(careerID:career,name:initial.name,world:played.world,report:played.report,compact:played.compact,continuation:.matchPresentation)
        try s.stage(record,for:command); try check(s.stagedResult(for:command) == record,"actual staged world/full report coherent bytes")
        let committed = try s.finish(command); try check(committed.balance == 500,"match free")
        try check(s.resumeCurrent() == record,"actual match/full report/continuation persisted")
        try rejects("duplicate completed command cannot reroll") { _ = try s.finish(command) }
        let loaded = try s.loadCareer(career,expectedRevision:committed.revision)
        try check(loaded.balance == 499 && loaded.ledger.count == 2,"explicit load one credit")
        try rejects("stale duplicate load") { _ = try s.loadCareer(career,expectedRevision:committed.revision) }
        for _ in 0..<3 { try check(s.resumeCurrent() == record,"free current resume full report") }
        try check(s.library().balance == 499 && s.library().revision == loaded.revision,"resume no debit/revision change")
        let saved = try s.reserve(action:.saveCareer,careerID:career,expectedRevision:loaded.revision,input:.object(["manual_name":.string("After match")]))
        try s.stage(record,for:saved); let savedState = try s.finish(saved); try check(savedState.balance == 499,"save free")
        try rejects("unknown handle in same account") { _ = try s.loadCareer("22222222-2222-4222-8222-222222222222",expectedRevision:savedState.revision) }
        let bytes = try Data(contentsOf:headURL(root))
        try rejects("publication authorization fence") { _ = try s.loadCareer(career,expectedRevision:savedState.revision,authorize:{throw Failure.injected}) }
        try check(Data(contentsOf:headURL(root)) == bytes,"fence failure no write")
        print("MEASURE real world=\(try record.world.state.encoded().count) report=\(try record.report!.encoded().count) compact=\(try record.compact!.encoded().count) blob=\(try Data(contentsOf:root.appendingPathComponent(account).appendingPathComponent(command.candidateKey+".json")).count)")
        try faultControls(); try corruptionControls(); try limits(); try processControls(); try exhaustion(); try namespaceAndLock(); try metadataControls()
        print("PASS \(checks) local store checks; \(crashes) actual SIGKILL windows; \(races) two-process CAS races; actual Swift world/full report roundtrip. Injected durable claims, not real Keychain/device acceptance.")
    }
    static func faultControls() throws {
        for point in [LocalStoreFaultPoint.fileWrite,.fileSync,.fileRename,.directorySync,.beforeHeadReplace,.afterHeadReplace,.beforeWitnessUpdate,.afterWitnessUpdate] {
            let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root), before = try s.library(), claim = try StoreTestClaims(root).load(accountKey:account)
            var fired = false
            let bad = try store(root,fault:{hit in if hit == point && !fired { fired = true; throw Failure.injected }})
            try rejects("injected \(point)") { _ = try bad.loadCareer(career,expectedRevision:before.revision) }
            try check(fired,"fault point reached")
            let after = try s.library(), committed = [.afterHeadReplace,.beforeWitnessUpdate,.afterWitnessUpdate].contains(point)
            try check(after.balance == (committed ? 499 : 500),"fault old-or-new no split debit \(point)")
            try check(after.pending == nil && after.currentCareerID == career,"fault current reference coherent")
            if committed { try check(after.revision == before.revision+1,"lost reply adopts exact successor"); try rejects("lost reply no duplicate debit") { _ = try s.loadCareer(career,expectedRevision:before.revision) } }
            else { try check(StoreTestClaims(root).load(accountKey:account) == claim,"prepublication witness unchanged") }
        }
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root), before = try s.library(), marker = try StoreTestClaims(root).load(accountKey:account)
        let failAfterRename = try store(root,fault:{if $0 == .afterHeadReplace { throw Failure.injected }})
        try rejects("head published before witness") { _ = try failAfterRename.loadCareer(career,expectedRevision:before.revision) }
        let noBarrier = try store(root,fault:{if $0 == .directorySync { throw Failure.injected }})
        for _ in 0..<2 { try rejects("repeated repair directory sync failure") { _ = try noBarrier.library() }; try check(StoreTestClaims(root).load(accountKey:account) == marker,"failed barrier cannot advance claim") }
        try check(s.library().balance == 499,"repair only after actual barrier succeeds")
        let initRoot = try directory(); defer { try? FileManager.default.removeItem(at:initRoot) }; let c = try StoreTestClaims(initRoot); c.failAdd = true; let initStore = try store(initRoot,claims:c)
        try rejects("claim add failure") { _ = try initStore.openAccount() }; try check(!FileManager.default.fileExists(atPath:headURL(initRoot).path),"no head before durable claim")
        c.failAdd = false; c.failReplace = true; try rejects("claim finalization failure") { _ = try initStore.openAccount() }; c.failReplace = false
        try check(initStore.openAccount().balance == 500 && initStore.openAccount().ledger.count == 1,"exact genesis repair not second grant")
    }
    static func corruptionControls() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root), old = try Data(contentsOf:headURL(root)), before = try s.library()
        _ = try s.loadCareer(career,expectedRevision:before.revision); let current = try Data(contentsOf:headURL(root))
        try write(old,to:headURL(root)); try rejects("old account head rollback") { _ = try s.openAccount() }; try write(current,to:headURL(root))
        try FileManager.default.removeItem(at:headURL(root)); try rejects("missing claimed data no regrant") { _ = try s.openAccount() }; try write(current,to:headURL(root))
        var corrupt = current; corrupt[corrupt.count/2] ^= 1; try write(corrupt,to:headURL(root)); try rejects("corrupt claimed data no regrant") { _ = try s.openAccount() }; try write(current,to:headURL(root))
        let claims = try StoreTestClaims(root), marker = try claims.load(accountKey:account)!; try FileManager.default.removeItem(at:claims.path(account)); try rejects("missing claim with existing head") { _ = try s.openAccount() }; try claims.write(marker)
        let fail = try store(root,fault:{if $0 == .beforeWitnessUpdate { throw Failure.injected }}); try rejects("prepare un-witnessed successor") { _ = try fail.loadCareer(career,expectedRevision:s.library().revision) }
        let successor = try Data(contentsOf:headURL(root)), predecessorURL = root.appendingPathComponent(account).appendingPathComponent("predecessor.json"), predecessor = try Data(contentsOf:predecessorURL)
        try FileManager.default.removeItem(at:predecessorURL); try rejects("missing exact predecessor cannot repair") { _ = try s.library() }; try write(predecessor,to:predecessorURL)
        var forged = try LocalStoreCodec.unwrap(successor,maximumBytes:LocalGameStore.headLimit).object!
        forged["balance"] = .integer(500); forged["ledger"] = .array([forged["ledger"]!.array![0]])
        try write(LocalStoreCodec.wrap(.object(forged)),to:headURL(root)); try rejects("rechecksummed successor cannot erase load history") { _ = try s.library() }; try write(successor,to:headURL(root)); try check(s.library().balance == 498,"valid successor recovery preserves both debits")
        try rejects("strict raw duplicate key") { _ = try LocalStoreCodec.unwrap(Data("{\"schema_version\":1,\"schema_version\":1,\"payload\":{},\"sha256\":\"x\"}".utf8),maximumBytes:1024) }
        try rejects("raw numeric spelling/type") { _ = try LocalStoreCodec.unwrap(Data("{\"schema_version\":1e0,\"payload\":{},\"sha256\":\"x\"}".utf8),maximumBytes:1024) }
        try rejects("nonfile root") { _ = try LocalGameStore(root:URL(string:"https://invalid.example")!,accountKey:account,claims:claims) }
        try rejects("path selector account") { _ = try LocalGameStore(root:root,accountKey:"../escape",claims:claims) }
    }
    static func padded(_ bytes: Int) -> LocalJSONValue { .object(["p":.string(String(repeating:"x",count:bytes-8))]) }
    static func limits() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root), before = try Data(contentsOf:headURL(root))
        let world = try tinyWorld(); var fields = world.state.object!; fields["padding"] = .string(""); let empty = try LocalJSONValue.object(fields).encoded().count
        fields["padding"] = .string(String(repeating:"x",count:LocalCareerRecord.worldLimit-empty)); let maximumWorld = try LocalWorldState(state:.object(fields))
        let maximum = try LocalCareerRecord(careerID:career,name:"Maximum local storage control",world:maximumWorld,selection:padded(LocalCareerRecord.detailLimit),report:padded(LocalCareerRecord.reportLimit),compact:padded(LocalCareerRecord.compactLimit),weekly:padded(LocalCareerRecord.detailLimit))
        let p = try s.reserve(action:.saveCareer,careerID:career,expectedRevision:s.library().revision,input:.object(["test_storage_only":.bool(true)])); try s.stage(maximum,for:p)
        let size = try Data(contentsOf:root.appendingPathComponent(account).appendingPathComponent(p.candidateKey+".json")).count
        try check(size > 16*1024*1024 && size < LocalGameStore.blobLimit,"operation-specific aggregate encoder beyond old16MiB")
        try check(s.stagedResult(for:p) == maximum,"maximum perfield aggregate decode roundtrip")
        print("MEASURE maximum supported record blob=\(size) limit=\(LocalGameStore.blobLimit)")
        for field in ["selection","report","compact","weekly"] {
            let cap = field == "report" ? LocalCareerRecord.reportLimit : field == "compact" ? LocalCareerRecord.compactLimit : LocalCareerRecord.detailLimit
            try rejects("\(field) one byte over") { _ = try LocalCareerRecord(careerID:career,name:"Over",world:world,selection:field == "selection" ? padded(cap+1) : nil,report:field == "report" ? padded(cap+1) : nil,compact:field == "compact" ? padded(cap+1) : nil,weekly:field == "weekly" ? padded(cap+1) : nil) }
        }
        fields["padding"] = .string(String(repeating:"x",count:LocalCareerRecord.worldLimit-empty+1)); try rejects("world one byte over") { _ = try LocalWorldState(state:.object(fields)) }
        let untouched = try Data(contentsOf:headURL(root)); try check(untouched != before,"only pending reservation changed head")
        let files = try LocalGameFiles(root:root,accountKey:account,fault:{_ in})
        for cap in [LocalGameStore.headLimit,LocalGameStore.blobLimit] {
            let overhead = try LocalStoreCodec.wrap(padded(8),maximumBytes:cap).count-8
            let exact = try LocalStoreCodec.wrap(padded(cap-overhead),maximumBytes:cap)
            try check(exact.count == cap,"exact outer file budget")
            try check(LocalStoreCodec.unwrap(exact,maximumBytes:cap) == padded(cap-overhead),"exact wrapper budget reader")
            try files.write("budget-\(cap)",data:exact,maximumBytes:cap)
            try rejects("wrapper one byte over") { _ = try LocalStoreCodec.wrap(padded(cap-overhead+1),maximumBytes:cap) }
            try rejects("outer write one byte over") { var over = exact; over.append(0); try files.write("budget-\(cap)",data:over,maximumBytes:cap) }
            try check(files.read("budget-\(cap)",maximumBytes:cap) == exact,"overbudget no old-file damage")
        }
        try check(Data(contentsOf:headURL(root)) == untouched,"limit rejections no durable head mutation")
    }
    static func processControls() throws {
        for point in [LocalStoreFaultPoint.afterClaimAdd,.afterHeadReplace,.afterWitnessUpdate] {
            let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let p = try launch("initialize",root:root,revision:0,point:point); p.waitUntilExit(); try check(p.terminationReason == .uncaughtSignal && p.terminationStatus == SIGKILL,"actual init SIGKILL \(point)"); crashes += 1
            let s = try store(root); try check(s.openAccount().balance == 500 && s.openAccount().ledger.count == 1,"init kill exact one grant")
        }
        for (mode,point) in [("reserve",LocalStoreFaultPoint.afterHeadReplace),("reserve",.afterWitnessUpdate),("stage",.afterCandidateWrite),("finish",.afterHeadReplace),("finish",.afterWitnessUpdate),("load",.beforeHeadReplace),("load",.afterHeadReplace),("load",.afterWitnessUpdate)] {
            let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root); var revision = try s.library().revision
            if mode == "stage" || mode == "finish" { let p = try s.reserve(action:.saveCareer,careerID:career,expectedRevision:revision,input:.object(["test_storage_only":.string("fixed-original")])); revision = p.reservedRevision; if mode == "finish" { try s.stage(tinyRecord(),for:p) } }
            let p = try launch(mode,root:root,revision:revision,point:point); p.waitUntilExit(); try check(p.terminationReason == .uncaughtSignal && p.terminationStatus == SIGKILL,"actual \(mode) SIGKILL \(point)"); crashes += 1
            let reopened = try store(root), state = try reopened.library()
            if mode == "reserve" || mode == "stage" {
                let pending = try reopened.pendingWork()!; try check(state.balance == 500 && state.pending == pending.command,"restart exposes original pending no debit")
                try rejects("pending blocks new command") { _ = try reopened.reserve(action:.saveCareer,careerID:career,expectedRevision:state.revision,input:.object([:])) }
                if mode == "reserve" { try check(reopened.stagedResult(for:pending.command) == nil,"restart never auto computes candidate"); try reopened.stage(pending.source!,for:pending.command) }
                else { try check(reopened.stagedResult(for:pending.command) == tinyRecord(),"original staged result survives kill") }
                _ = try reopened.finish(pending.command); try check(reopened.library().balance == 500,"explicit finish no repeat effect")
            } else if mode == "finish" { try check(state.pending == nil && state.balance == 500 && reopened.resumeCurrent() == tinyRecord(),"restart repairs exact committed result without computation") }
            else { let balance: Int64 = point == .beforeHeadReplace ? 500 : 499; try check(state.balance == balance && state.pending == nil,"load kill atomic debit/current pointer"); _ = try reopened.resumeCurrent(); try check(reopened.library().balance == balance,"load lost reply free resume") }
        }
        for mode in ["create","reserve","load"] {
            let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }
            let s: LocalGameStore
            if mode == "create" { s = try store(root); _ = try s.openAccount() } else { s = try setup(root) }
            let revision = try s.library().revision
            let a = try launch(mode,root:root,revision:revision), b = try launch(mode,root:root,id:mode == "create" ? "22222222-2222-4222-8222-222222222222" : career,revision:revision)
            a.waitUntilExit(); b.waitUntilExit(); try check([a.terminationStatus,b.terminationStatus].sorted() == [0,20],"one two-process CAS winner \(mode)"); races += 1
            let state = try s.library(); try check(state.balance == (mode == "load" ? 499 : 500),"race no duplicate debit")
        }
    }
    static func namespaceAndLock() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }
        let a = try setup(root), claims = try StoreTestClaims(root), secondKey = String(repeating:"b",count:64)
        let b = try LocalGameStore(root:root,accountKey:secondKey,claims:claims); let second = try b.openAccount()
        let aBytes = try Data(contentsOf:headURL(root)), bPath = root.appendingPathComponent(secondKey).appendingPathComponent("account.json"), bBytes = try Data(contentsOf:bPath)
        let aClaim = try claims.load(accountKey:account), bClaim = try claims.load(accountKey:secondKey)
        do { _ = try b.loadCareer(career,expectedRevision:second.revision); throw Failure.failed("second account opened first account career") }
        catch LocalStoreFailure.unknownCareer { checks += 1 }
        do { _ = try b.resumeCurrent(); throw Failure.failed("second account resumed first account current") }
        catch LocalStoreFailure.noCurrentCareer { checks += 1 }
        try check(Data(contentsOf:headURL(root)) == aBytes && Data(contentsOf:bPath) == bBytes,"both namespace heads unchanged")
        try check(claims.load(accountKey:account) == aClaim && claims.load(accountKey:secondKey) == bClaim,"both namespace claims unchanged")
        try check(a.library().balance == 500 && b.library().balance == 500,"both namespace balances unchanged")
        let holder = try launch("hold",root:root,revision:a.library().revision)
        defer { if holder.isRunning { kill(holder.processIdentifier,SIGKILL); holder.waitUntilExit() } }
        let ready = root.appendingPathComponent("held.ready"), deadline = Date().addingTimeInterval(5)
        while !FileManager.default.fileExists(atPath:ready.path) && holder.isRunning && Date() < deadline { Thread.sleep(forTimeInterval:0.01) }
        try check(FileManager.default.fileExists(atPath:ready.path) && holder.isRunning,"child actually holds account flock")
        do { _ = try a.loadCareer(career,expectedRevision:3); throw Failure.failed("held lock admitted second writer") }
        catch LocalStoreFailure.busy { checks += 1 }
        kill(holder.processIdentifier,SIGKILL); holder.waitUntilExit()
        try check(holder.terminationReason == .uncaughtSignal && holder.terminationStatus == SIGKILL,"actual held-lock SIGKILL releases advisory lock"); crashes += 1
        try check(a.library().balance == 500 && Data(contentsOf:headURL(root)) == aBytes,"held-lock denial changes no credit/head")
        try check(a.resumeCurrent() == tinyRecord(),"new process lock released with original career")
    }
    static func metadataControls() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root)
        let p = try s.reserve(action:.saveCareer,careerID:career,expectedRevision:s.library().revision,input:.object(["test_storage_only":.bool(true)]))
        let before = try Data(contentsOf:headURL(root)), candidate = root.appendingPathComponent(account).appendingPathComponent(p.candidateKey+".json")
        for bad in ["oversized club","empty club","missing human club","zero season","oversized season","zero week"] {
            var fields = try tinyWorld().state.object!
            if bad == "oversized club" || bad == "empty club" { fields["clubs"] = .array([.object(["name":.string(bad == "empty club" ? "" : String(repeating:"x",count:4097))])]) }
            else if bad == "missing human club" { fields["human_club_key"] = .integer(5) }
            else { var c = fields["calendar"]!.object!; c[bad == "zero week" ? "week" : "season"] = .integer(bad == "oversized season" ? Int64.max : 0); fields["calendar"] = .object(c) }
            let record = try LocalCareerRecord(careerID:career,name:"Metadata storage control",world:LocalWorldState(state:.object(fields)))
            try rejects("candidate metadata before write: \(bad)") { try s.stage(record,for:p) }
            try check(!FileManager.default.fileExists(atPath:candidate.path),"invalid metadata leaves no immutable candidate")
            try check(Data(contentsOf:headURL(root)) == before && s.library().pending == p,"invalid metadata leaves original pending recoverable")
        }
        var fields = try tinyWorld().state.object!; fields["clubs"] = .array([.object(["name":.string(String(repeating:"x",count:4096))])])
        let exact = try LocalCareerRecord(careerID:career,name:String(repeating:"n",count:128),world:LocalWorldState(state:.object(fields)))
        try s.stage(exact,for:p); _ = try s.finish(p)
        try check(s.resumeCurrent() == exact,"metadata exact caps roundtrip after rejected unsupported candidates")
    }
    static func exhaustion() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at:root) }; let s = try setup(root)
        for _ in 0..<500 { let revision = try s.library().revision; _ = try s.loadCareer(career,expectedRevision:revision) }
        let state = try s.library(), bytes = try Data(contentsOf:headURL(root)); try check(state.balance == 0 && state.ledger.count == 501,"500 actual local debits exhaust grant")
        try rejects("zero credit load") { _ = try s.loadCareer(career,expectedRevision:state.revision) }; try check(Data(contentsOf:headURL(root)) == bytes,"zero credit no durable effect"); _ = try s.resumeCurrent(); try check(s.library().balance == 0,"resume remains free at zero")
    }
}
