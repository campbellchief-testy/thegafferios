import Foundation
import Darwin

/// Injected durable claim fixture only; never queries/writes real Keychain or installed profiles.
final class S2Claims:LocalAccountClaimStore {
    let directory:URL
    private let lock=NSRecursiveLock()
    var failBeforeReplace=false,failAfterReplace=false
    init(directory:URL) throws {self.directory=directory}
    private func file(_ key:String)->URL {directory.appendingPathComponent(key+".json")}
    func load(accountKey:String) throws -> LocalAccountClaim? {
        lock.lock();defer{lock.unlock()};let path=file(accountKey)
        guard FileManager.default.fileExists(atPath:path.path) else{return nil}
        return try LocalAccountClaim(data:Data(contentsOf:path))
    }
    private func write(_ claim:LocalAccountClaim) throws {
        let path=file(claim.accountKey);try claim.json.encoded(maximumBytes:4096).write(to:path,options:.atomic)
        guard chmod(path.path,0o600)==0 else{throw LocalStoreFailure.claimUnavailable}
        let fd=Darwin.open(path.path,O_RDONLY|O_NOFOLLOW);guard fd>=0 else{throw LocalStoreFailure.claimUnavailable};defer{Darwin.close(fd)}
        let dir=Darwin.open(directory.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);guard dir>=0 else{throw LocalStoreFailure.claimUnavailable};defer{Darwin.close(dir)}
        guard fsync(fd)==0,fsync(dir)==0 else{throw LocalStoreFailure.claimUnavailable}
    }
    func addInitializing(_ claim:LocalAccountClaim) throws {
        lock.lock();defer{lock.unlock()}
        guard claim.phase == .initializing,try load(accountKey:claim.accountKey)==nil else{throw LocalStoreFailure.claimUnavailable};try write(claim)
    }
    func replace(expected:LocalAccountClaim,with next:LocalAccountClaim) throws {
        lock.lock();defer{lock.unlock()}
        guard !failBeforeReplace,next.accountKey==expected.accountKey,next.genesisID==expected.genesisID,next.phase == .ready,next.revision>expected.revision,try load(accountKey:expected.accountKey)==expected else{throw LocalStoreFailure.claimUnavailable}
        try write(next)
        if failAfterReplace{throw LocalStoreFailure.claimUnavailable}
    }
}

@main struct S2Tests {
    enum Failure:Error {case failed(String),injected}
    static var checks=0
    static let account=String(repeating:"a",count:64),career="20000000-0000-4000-8000-000000000001"
    static func check(_ value:@autoclosure()throws->Bool,_ label:String) throws {
        guard try value() else{throw Failure.failed(label)};checks += 1
        if ProcessInfo.processInfo.environment["GAFFER_SQLITE_S2_DIAGNOSTIC"]=="1"{print("CHECK \(checks) \(label)");fflush(stdout)}
    }
    static func reject(_ expected:LocalStoreFailure,_ work:()throws->Void,_ label:String) throws {
        do{try work();throw Failure.failed("accepted "+label)}catch let actual as LocalStoreFailure{try check(actual==expected,label+" error category: "+String(describing:actual))}
    }
    static func rejectAny(_ work:()throws->Void,_ label:String) throws {
        do{try work()}catch{checks += 1;return};throw Failure.failed("accepted "+label)
    }
    static func physical(_ path:String) throws -> String {
        guard let pointer=Darwin.realpath(path,nil) else{throw Failure.failed("realpath")};defer{free(pointer)};return String(cString:pointer)
    }
    static func directory() throws -> URL {
        let url=URL(fileURLWithPath:try physical(NSTemporaryDirectory())).appendingPathComponent("gaffer-sqlite-s2-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:url,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700]);return url
    }
    static func subdirectory(_ parent:URL,_ name:String) throws -> URL {
        let url=parent.appendingPathComponent(name);try FileManager.default.createDirectory(at:url,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700]);return url
    }
    static func tinyRecord(id:String=career,club:String="Storage control") throws -> LocalCareerRecord {
        // Storage-shape fixture, deliberately not a playable/canned production world.
        try LocalCareerRecord(careerID:id,name:"Storage-only record",world:LocalWorldState(state:.object(["human_club_key":.integer(0),"clubs":.array([.object(["name":.string(club)])]),"calendar":.object(["season":.integer(1),"week":.integer(1)]),"storage_test_only":.bool(true)])))
    }
    static func make(_ root:URL,claims:S2Claims,fault:@escaping(SQLiteStoreFaultPoint)throws->Void = {_ in},key:String=account) throws -> LocalSQLiteGameStore {
        if ProcessInfo.processInfo.environment["GAFFER_SQLITE_S2_DIAGNOSTIC"]=="1" {
            print("STORE_INIT rootPhysicalMatch=\(root.path == (try physical(root.path))) standardizedPhysicalMatch=\(root.standardizedFileURL.path == (try physical(root.path)))");fflush(stdout)
        }
        return try LocalSQLiteGameStore(root:root,accountKey:key,claims:claims,protection:.temporaryTestPOSIX,fault:fault)
    }
    static func initialize(_ root:URL) throws -> (LocalSQLiteGameStore,S2Claims) {
        let claims=try S2Claims(directory:subdirectory(root,"claims")),store=try make(root,claims:claims)
        _ = try store.openAccount();let result=try tinyRecord(),capture=try store.captureCurrent()
        let prepared=try store.preflight(capture:capture,action:.createCareer,careerID:career,input:.object(["storage_test_only":.bool(true)]),result:result)
        _ = try store.reservePrepared(prepared,authorize:{});try store.stagePrepared(prepared,authorize:{});_ = try store.finish(prepared.command)
        return(store,claims)
    }
    static func heads(_ store:LocalSQLiteGameStore) throws -> [SQLiteHeadRole:SQLiteHead] {
        let db=try LocalSQLiteConnection(atTrustedURL:store.databaseURL,creationPolicy:.readOnlyExisting,protection:.temporaryTestPOSIX);defer{try? db.close()}
        return try db.withReadTransaction {var result:[SQLiteHeadRole:SQLiteHead]=[:];for role in [SQLiteHeadRole.current,.predecessor]{result[role]=try db.head(role)};return result}
    }
    static func basics() throws {
        print("STEP nil-claim/grant/free reads/preflight/current/ABA/original candidate recovery");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)}
        let claims=try S2Claims(directory:subdirectory(root,"claims")),store=try make(root,claims:claims)
        try reject(.uninitialized,{_ = try store.library()},"free read does not initialize DB")
        try check(!FileManager.default.fileExists(atPath:store.databaseURL.path),"free read creates no database")
        try rejectAny({_ = try store.openAccount(authorize:{throw Failure.injected})},"open lease before claim/grant")
        try check(claims.load(accountKey:account)==nil && !FileManager.default.fileExists(atPath:store.databaseURL.path),"denied native open leaves no claim/DB")
        var opening:SQLiteOpeningWitness?;let opened=try store.openAccount(recordOpening:{opening=$0})
        try check(opened.balance==500 && opened.ledger.count==1 && opened.revision==1,"one actual initial grant")
        let capture=try store.captureCurrent();try check(opening!.matches(capture),"genuine Store opening witness")
        let oldHeads=try heads(store),anchor=try claims.load(accountKey:account)
        _ = try store.openAccount();_ = try store.library();_ = try store.captureCurrent()
        try check(heads(store)==oldHeads && claims.load(accountKey:account)==anchor,"healthy free reads no head/claim changes")
        let record=try tinyRecord(),prepared=try store.preflight(capture:capture,action:.createCareer,careerID:career,input:.object(["original":.string("create")]),result:record)
        try rejectAny({_ = try store.reservePrepared(prepared,authorize:{throw Failure.injected})},"reserve invalidation before admission")
        try check(heads(store)==oldHeads && claims.load(accountKey:account)==anchor,"rejected admission no SQL/claim change")
        let command=try store.reservePrepared(prepared,authorize:{})
        try reject(.staleRevision,{_ = try store.reservePrepared(prepared,authorize:{})},"duplicate original reservation")
        let interrupted=try make(root,claims:claims,fault:{if $0 == .afterCandidateCommit{throw Failure.injected}})
        try rejectAny({try interrupted.stagePrepared(prepared,authorize:{})},"candidate committed/lost acknowledgement")
        let fresh=try make(root,claims:claims),pending=try fresh.captureCurrent()
        try check(pending.account.pending==command && pending.stagedRecord==record && fresh.pendingWork()?.source==nil,"fresh capture retains exact original pending+candidate")
        let collision=try LocalCareerRecord(careerID:career,name:"Different immutable candidate",world:record.world)
        try reject(.corrupt,{try fresh.stage(collision,for:command)},"differing immutable candidate collision")
        try reject(.corrupt,{_ = try fresh.preflightRecovery(capture:pending,result:collision)},"different recomputation cannot replace staged bytes")
        let altered=try LocalPendingCommand(accountKey:account,careerID:career,action:command.action,input:.object(["original":.string("rekeyed")]),source:command.source,reservedRevision:command.reservedRevision)
        try reject(.staleRevision,{_ = try fresh.finish(altered)},"changed pending input cannot finish original candidate")
        let recovery=try fresh.preflightRecovery(capture:pending,result:record)
        try fresh.stagePrepared(recovery,authorize:{});_ = try fresh.finish(command)
        try check(fresh.resumeCurrent()==record && fresh.library().balance==500,"original candidate finish, no wallet movement")
        try reject(.staleRevision,{_ = try fresh.finish(command)},"finished original command cannot repeat")
        let source=try fresh.captureCurrent(),save=try fresh.preflight(capture:source,action:.saveCareer,careerID:career,input:.object([:]),result:record)
        _ = try fresh.reservePrepared(save,authorize:{});try fresh.stagePrepared(save,authorize:{});_ = try fresh.finish(save.command)
        try check(fresh.captureCurrent().currentRecord==source.currentRecord,"genuine same-world head advance")
        try reject(.staleRevision,{try fresh.requireCurrent(source)},"same-world ABA rejected by exact head proof")
        let originalAttempt=SQLiteUncertainAttempt.mutation(source:source,command:save.command,result:record,reference:try save.expectedReference())
        try check(originalAttempt.proves(fresh.captureCurrent()),"exact original committed mutation proof")
        let next=try fresh.preflight(capture:fresh.captureCurrent(),action:.saveCareer,careerID:career,input:.object([:]),result:record)
        _ = try fresh.reservePrepared(next,authorize:{});try fresh.stagePrepared(next,authorize:{});_ = try fresh.finish(next.command)
        try check(!originalAttempt.proves(fresh.captureCurrent()),"unrelated newer same-world state cannot clear original uncertainty")
        let key=String(repeating:"b",count:64),other=try make(root,claims:claims,key:key)
        _ = try other.openAccount();try reject(.unknownCareer,{_ = try other.loadCareer(career,expectedRevision:1)},"actual second-account isolation")
        try check(other.library().balance==500 && fresh.library().balance==500,"namespace balance separation")
        try reject(.staleRevision,{try other.requireCurrent(fresh.captureCurrent())},"genuine foreign capture cannot rebind another namespace")
    }
    static func physicalRootControls() throws {
        print("STEP authoritative POSIX root and namespace symlink rejection");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let claims=try S2Claims(directory:subdirectory(root,"claims"))
        let alias=root.appendingPathComponent("physical-alias");try FileManager.default.createSymbolicLink(at:alias,withDestinationURL:root)
        try reject(.invalidInput,{_ = try make(alias,claims:claims)},"nonphysical root alias rejected without Foundation standardization")
        let namespace=root.appendingPathComponent("gaffer-sqlite-"+account),other=try subdirectory(root,"other-directory")
        try FileManager.default.createSymbolicLink(at:namespace,withDestinationURL:other)
        let store=try make(root,claims:claims);try reject(.inaccessible,{_ = try store.openAccount()},"namespace symlink cannot initialize database")
        try check(claims.load(accountKey:account)==nil && !FileManager.default.fileExists(atPath:other.appendingPathComponent("game.sqlite").path),"symlink rejection no claim/grant/database")
    }
    static func finalDatabaseSymlinkControls() throws {
        print("STEP final DB live/dangling symlinks: typed primitive and Store classification");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)}
        for dangling in [false,true] {
            let folder=try subdirectory(root,dangling ? "dangling":"live"),target=folder.appendingPathComponent("target"),link=folder.appendingPathComponent("game.sqlite")
            if !dangling {try Data([1,2,3]).write(to:target)}
            try FileManager.default.createSymbolicLink(at:link,withDestinationURL:target)
            for mode in [SQLiteCreationPolicy.createNew,.openExisting,.readOnlyExisting] {
                do {_ = try LocalSQLiteConnection(atTrustedURL:link,creationPolicy:mode,protection:.temporaryTestPOSIX);throw Failure.injected}
                catch let error as LocalSQLiteFailure {try check(error == .invalidInput,"final symlink invalidInput for every open policy")}
            }
            try check(dangling ? !FileManager.default.fileExists(atPath:target.path):Data(contentsOf:target)==Data([1,2,3]),"symlink target untouched")
        }
        let isolated=try directory();defer{try? FileManager.default.removeItem(at:isolated)}
        let (store,claims)=try initialize(isolated),anchor=try claims.load(accountKey:account),db=store.databaseURL,target=db.deletingLastPathComponent().appendingPathComponent("retained-db")
        try FileManager.default.moveItem(at:db,to:target);let bytes=try Data(contentsOf:target)
        try FileManager.default.createSymbolicLink(at:db,withDestinationURL:target)
        try reject(.corrupt,{_ = try store.library()},"final DB symlink maps to corrupt, not namespace inaccessible")
        try check(claims.load(accountKey:account)==anchor && Data(contentsOf:target)==bytes,"final DB symlink rejection preserves exact claim and database")
    }
    static func failuresAndBarriers() throws {
        print("STEP SQL transaction rollback/postcommit/witness/candidate uncertainty");fflush(stdout)
        for point in [SQLiteStoreFaultPoint.beforeHeadTransaction,.headWriteArmed,.afterHeadCommit,.beforeWitnessUpdate,.afterWitnessUpdate] {
            let root=try directory();defer{try? FileManager.default.removeItem(at:root)}
            let (original,claims)=try initialize(root),before=try original.captureCurrent(),oldHeads=try heads(original),anchor=try claims.load(accountKey:account)
            var fired=false,recoverySyncs=0
            let faulted=try make(root,claims:claims,fault:{if $0 == .beforeRecoveryMainSync{recoverySyncs += 1};if $0==point && !fired{fired=true;throw Failure.injected}})
            try rejectAny({_ = try faulted.loadCareer(career,expectedRevision:before.account.revision)},"fault "+point.rawValue)
            try check(fired,"actual requested SQL/witness fault reached")
            let postCommit=[SQLiteStoreFaultPoint.afterHeadCommit,.beforeWitnessUpdate,.afterWitnessUpdate].contains(point)
            if !postCommit {try check(heads(original)==oldHeads && claims.load(accountKey:account)==anchor,"transaction precommit rollback exact old head/predecessor/claim")}
            // A LATER public call on the SAME instance must execute the real barrier, not reuse old COMMIT evidence.
            let observed=try faulted.captureCurrent()
            let needsBarrier=postCommit && point != .afterWitnessUpdate
            try check(recoverySyncs == (needsBarrier ? 1:0),"same-instance successor recovery performs actual sync after prior operation fault")
            try check(observed.account.balance==(postCommit ? 499:500),"exact old-or-new paid Load, never split debit")
            let witness=SQLiteUncertainAttempt.load(source:before,target:before.currentReference!)
            try check(witness.proves(observed),"immutable exact original Load successor proof")
            if postCommit {try reject(.staleRevision,{_ = try faulted.loadCareer(career,expectedRevision:before.account.revision)},"old Load revision cannot recharge")}
        }
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)}
        let (store,claims)=try initialize(root),source=try store.captureCurrent(),anchor=try claims.load(accountKey:account)
        var fired=false
        let lost=try make(root,claims:claims,fault:{if $0 == .afterHeadCommit && !fired{fired=true;throw Failure.injected}})
        try rejectAny({_ = try lost.loadCareer(career,expectedRevision:source.account.revision)},"committed original Load reply loss")
        try check(claims.load(accountKey:account)==anchor,"lagging claim before explicit recovered-commit barrier")
        let durableHeads=try heads(lost)
        for point in [SQLiteStoreFaultPoint.beforeRecoveryMainSync,.afterRecoveryMainSync,.afterRecoveryDirectorySync] {
            var reached=false
            let failed=try make(root,claims:claims,fault:{if $0==point{reached=true;throw Failure.injected}})
            try rejectAny({_ = try failed.captureCurrent()},"injected recovery barrier phase "+point.rawValue)
            try check(reached && claims.load(accountKey:account)==anchor && heads(lost)==durableHeads,"barrier failure preserves exact old claim and committed SQL state")
        }
        let restarted=try make(root,claims:claims),reconciled=try restarted.captureCurrent()
        try check(reconciled.account.balance==499 && heads(restarted)==durableHeads,"actual VFS FULL +directory recovery changes only lagging witness")
        try check(SQLiteUncertainAttempt.load(source:source,target:source.currentReference!).proves(reconciled),"exact original paid successor proof after real barrier")
        let readyClaim=try claims.load(accountKey:account),healthy=try make(root,claims:claims,fault:{point in if point == .beforeRecoveryMainSync{throw Failure.failed("healthy free read invoked recovery sync")}})
        _ = try healthy.library();try check(heads(healthy)==durableHeads && claims.load(accountKey:account)==readyClaim,"healthy free read does not sync/write head/claim")
        let genesisRoot=try directory();defer{try? FileManager.default.removeItem(at:genesisRoot)}
        let genesisClaims=try S2Claims(directory:subdirectory(genesisRoot,"claims"))
        var sameInstanceGenesisSyncs=0
        let initial=try make(genesisRoot,claims:genesisClaims,fault:{if $0 == .beforeRecoveryMainSync{sameInstanceGenesisSyncs += 1};if $0 == .afterGenesisCommit || $0 == .afterRecoveryMainSync{throw Failure.injected}})
        try rejectAny({_ = try initial.openAccount()},"actual interrupted committed genesis")
        let initializing=try genesisClaims.load(accountKey:account),genesisHeads=try heads(initial)
        try check(initializing?.phase == .initializing && initializing?.revision==0,"initializing witness not blessed by failed response")
        try rejectAny({_ = try initial.library()},"same-instance genesis recovery must reach real sync despite earlier successful COMMIT")
        try check(sameInstanceGenesisSyncs==1 && genesisClaims.load(accountKey:account)==initializing && heads(initial)==genesisHeads,"same-instance genesis barrier failure preserves original initializing claim")
        var hit=false
        let stopped=try make(genesisRoot,claims:genesisClaims,fault:{if $0 == .afterRecoveryMainSync{hit=true;throw Failure.injected}})
        try rejectAny({_ = try stopped.library()},"initializing recovery after-main-sync fault")
        try check(hit && genesisClaims.load(accountKey:account)==initializing && heads(initial)==genesisHeads,"failed genesis barrier no second grant/witness")
        let completed=try make(genesisRoot,claims:genesisClaims),genesis=try completed.library()
        try check(genesis.balance==500 && genesis.ledger.count==1 && genesisClaims.load(accountKey:account)?.genesisID==initializing?.genesisID && heads(completed)==genesisHeads,"same original genesis after actual recovery barrier")
    }
    static func walletAndLimits() throws {
        print("STEP 500 actual ordinary Load transactions and unchanged shared encoding limits");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let (store,claims)=try initialize(root)
        for i in 0..<500 {let before=try store.library();let result=try store.loadCareer(career,expectedRevision:before.revision);try check(result.balance==499-Int64(i) && result.ledger.count==i+2,"actual paid debit "+String(i))}
        let exhausted=try store.captureCurrent(),headsBefore=try heads(store),anchor=try claims.load(accountKey:account)
        try reject(.insufficientCredits,{_ = try store.loadCareer(career,expectedRevision:exhausted.account.revision)},"no credit501")
        for _ in 0..<3 {_ = try store.resumeCurrent();_ = try store.library()}
        try check(heads(store)==headsBefore && claims.load(accountKey:account)==anchor,"zero-credit free reads do not charge/change head")
        let result=try tinyRecord(),exact=LocalJSONValue.object(["v":.string(String(repeating:"x",count:LocalCareerRecord.detailLimit-8))])
        try check(exact.encoded().count==LocalCareerRecord.detailLimit,"exact64KiB command input")
        _ = try store.preflight(capture:exhausted,action:.saveCareer,careerID:career,input:exact,result:result)
        try reject(.invalidInput,{_ = try store.preflight(capture:exhausted,action:.saveCareer,careerID:career,input:.object(["v":.string(String(repeating:"x",count:LocalCareerRecord.detailLimit-7))]),result:result)},"input one-byte-over before reservation")
        try check(heads(store)==headsBefore,"oversize input no head/predecessor change")
        #if GAFFER_SQLITE_S2_TESTING && GAFFER_SQLITE_S1_TESTING
        let fullRoot=try directory();defer{try? FileManager.default.removeItem(at:fullRoot)};let (healthy,fullClaims)=try initialize(fullRoot),current=try healthy.captureCurrent()
        let large=try LocalCareerRecord(careerID:career,name:result.name,world:result.world,report:.object(["storage_test_only":.string(String(repeating:"x",count:200_000))]))
        let prepared=try healthy.preflight(capture:current,action:.saveCareer,careerID:career,input:.object([:]),result:large);_ = try healthy.reservePrepared(prepared,authorize:{})
        let before=try heads(healthy),claimBefore=try fullClaims.load(accountKey:account),limited=try make(fullRoot,claims:fullClaims)
        try limited.constrainTemporaryCapacityForTesting()
        try reject(.persistenceFailed,{try limited.stagePrepared(prepared,authorize:{})},"actual SQLite FULL is persistence failure, not size/stale")
        try check(heads(healthy)==before && fullClaims.load(accountKey:account)==claimBefore,"FULL leaves original pending/head/claim")
        try healthy.stagePrepared(prepared,authorize:{});_ = try healthy.finish(prepared.command)
        #endif
    }
    static func authorityControls() throws {
        print("STEP actual native authority admission and finite already-admitted steps; application publication remains separate");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let(store,claims)=try initialize(root),capture=try store.captureCurrent(),before=try heads(store),anchor=try claims.load(accountKey:account)
        let prepared=try store.preflight(capture:capture,action:.saveCareer,careerID:career,input:.object([:]),result:capture.currentRecord!)
        let authority=LocalContextAuthority(),old=authority.current();try authority.begin(old);let current=authority.replaceView()
        do{_ = try store.reservePrepared(prepared,authorize:{try authority.admit(old,steps:["reserve"]).consume("reserve")});throw Failure.failed("stale authority accepted")}
        catch LocalControllerFailure.staleContext{checks += 1};authority.end()
        try check(heads(store)==before && claims.load(accountKey:account)==anchor,"actual admission invalidation before write preserves SQL/witness")
        try authority.begin(current);let lease=try authority.admit(current,steps:["reserve","stage","finish"]);authority.invalidate();authority.end()
        _ = try store.reservePrepared(prepared,authorize:{try lease.consume("reserve")});try store.stagePrepared(prepared,authorize:{try lease.consume("stage")});_ = try store.finish(prepared.command,authorize:{try lease.consume("finish")})
        do{try authority.check(current);throw Failure.failed("late result published")}
        catch LocalControllerFailure.staleContext{checks += 1}
        do{try lease.consume("finish");throw Failure.failed("finite lease reused")}
        catch LocalControllerFailure.staleContext{checks += 1}
        try check(store.library().balance==500 && store.library().ledger.count==1,"admitted finite operation finishes once without wallet movement")
    }
    final class Outcome:@unchecked Sendable {let lock=NSLock();var error:Error?;func set(_ e:Error){lock.lock();error=e;lock.unlock()}}
    static func sameInstanceConcurrency() throws {
        print("STEP same-instance namespace ownership spans DB commit through witness");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let (_,claims)=try initialize(root)
        let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0),done=DispatchSemaphore(value:0),outcome=Outcome()
        let store=try make(root,claims:claims,fault:{if $0 == .afterHeadCommit{entered.signal();guard release.wait(timeout:.now()+10) == .success else{throw Failure.failed("release timeout")}}})
        let before=try store.captureCurrent(),anchor=try claims.load(accountKey:account)
        DispatchQueue.global().async {defer{done.signal()};do{_ = try store.loadCareer(career,expectedRevision:before.account.revision)}catch{outcome.set(error)}}
        try check(entered.wait(timeout:.now()+10) == .success,"actual SQL commit callback reached")
        try reject(.busy,{_ = try store.library()},"same-instance concurrent call cannot overlap claim fence")
        let other=try make(root,claims:claims);try reject(.busy,{_ = try other.loadCareer(career,expectedRevision:before.account.revision)},"another Store cannot advance second unwitnessed head")
        try check(claims.load(accountKey:account)==anchor,"witness remains old while held")
        release.signal();try check(done.wait(timeout:.now()+10) == .success,"same-instance original operation completes")
        outcome.lock.lock();let error=outcome.error;outcome.lock.unlock();if let error{throw error}
        try check(store.library().balance==499,"one concurrent paid outcome")
    }
    static func child(_ args:[String]) throws -> Bool {
        guard args.count>=3,args[1].hasPrefix("--child-") else{return false}
        let mode=args[1],root=URL(fileURLWithPath:args[2]),claims=try S2Claims(directory:root.appendingPathComponent("claims"))
        if ["--child-kill-genesis","--child-kill-load","--child-kill-stage"].contains(mode) {
            guard let point=SQLiteStoreFaultPoint(rawValue:args[3]),[SQLiteStoreFaultPoint.afterClaimAdd,.genesisWriteArmed,.afterGenesisCommit,.headWriteArmed,.afterHeadCommit,.beforeWitnessUpdate,.afterWitnessUpdate,.candidateWriteArmed,.afterCandidateCommit].contains(point) else{throw Failure.failed("invalid fixed kill window")}
            let store=try make(root,claims:claims,fault:{if $0==point{try Data().write(to:root.appendingPathComponent("kill-ready"));let end=Date().addingTimeInterval(15);while Date()<end{Thread.sleep(forTimeInterval:0.02)};throw Failure.failed("parent did not kill test child")}})
            if mode=="--child-kill-genesis"{_ = try store.openAccount()}
            else if mode=="--child-kill-load"{_ = try store.loadCareer(career,expectedRevision:Int64(args[4])!)}
            else{let capture=try store.captureCurrent(),prepared=try store.preflightRecovery(capture:capture,result:capture.currentRecord!);try store.stagePrepared(prepared,authorize:{})}
            throw Failure.failed("requested actual kill window not reached")
        }
        if mode=="--child-direct-writer" {
            // Separate process deliberately bypasses namespace flock to test SQLite's own retained shared READ lock.
            let db=try LocalSQLiteConnection(atTrustedURL:root,creationPolicy:.openExisting,protection:.temporaryTestPOSIX);defer{try? db.close()}
            guard let old=try db.head(.current) else{throw Failure.failed("direct writer missing source")}
            var next=try LocalSQLiteHeadCodec.decode(old)
            guard let id=next.current,next.balance>0 else{throw Failure.failed("direct writer needs owned current")}
            next.revision += 1;next.previousRevision=old.revision;next.previousHash=old.hash;next.balance -= 1
            next.ledger.append(.object(["id":.string("load-\(next.revision)"),"revision":.integer(next.revision),"kind":.string("load"),"career_id":.string(id),"delta":.integer(-1),"balance":.integer(next.balance)]))
            let row=try LocalSQLiteHeadCodec.row(next)
            do{try db.withImmediateTransaction{try db.advanceHead(expectedRevision:old.revision,expectedHash:old.hash,expectedCanonical:old.canonical,next:row)};exit(0)}
            catch LocalSQLiteFailure.busy{exit(10)}catch LocalSQLiteFailure.locked{exit(10)}
        }
        if mode=="--child-race" {
            let revision=Int64(args[3])!,tag=args[4],store=try make(root,claims:claims)
            try Data().write(to:root.appendingPathComponent("ready-"+tag))
            let deadline=Date().addingTimeInterval(10);while !FileManager.default.fileExists(atPath:root.appendingPathComponent("go").path){guard Date()<deadline else{throw Failure.failed("race gate timeout")};Thread.sleep(forTimeInterval:0.01)}
            do{_ = try store.loadCareer(career,expectedRevision:revision);exit(0)}catch LocalStoreFailure.busy{exit(10)}catch LocalStoreFailure.staleRevision{exit(11)}
        }
        if mode=="--child-hold" {
            let revision=Int64(args[3])!,store=try make(root,claims:claims,fault:{if $0 == .afterHeadCommit{try Data().write(to:root.appendingPathComponent("holding"));let deadline=Date().addingTimeInterval(15);while !FileManager.default.fileExists(atPath:root.appendingPathComponent("release").path){guard Date()<deadline else{throw Failure.failed("hold gate timeout")};Thread.sleep(forTimeInterval:0.01)}}})
            _ = try store.loadCareer(career,expectedRevision:revision);return true
        }
        throw Failure.failed("unknown test child mode")
    }
    static func spawn(_ args:[String]) throws -> Process {let p=Process();p.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);p.arguments=args;try p.run();return p}
    static func waitFile(_ path:URL) throws {let deadline=Date().addingTimeInterval(10);while !FileManager.default.fileExists(atPath:path.path){guard Date()<deadline else{throw Failure.failed("child marker timeout")};Thread.sleep(forTimeInterval:0.01)}}
    static func barrierReadLockControls() throws {
        print("STEP actual separate-process SQLite writer remains blocked throughout VFS/directory recovery READ lock");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let (store,claims)=try initialize(root),before=try store.captureCurrent()
        let lost=try make(root,claims:claims,fault:{if $0 == .afterHeadCommit{throw Failure.injected}})
        try rejectAny({_ = try lost.loadCareer(career,expectedRevision:before.account.revision)},"prepare actual unwitnessed committed Load")
        let anchor=try claims.load(accountKey:account),unchanged=try heads(store)
        var observed=Set<String>()
        let recovered=try make(root,claims:claims,fault:{point in
            if [SQLiteStoreFaultPoint.beforeRecoveryMainSync,.afterRecoveryMainSync,.afterRecoveryDirectorySync].contains(point) {
                let child=try spawn(["--child-direct-writer",store.databaseURL.path]);child.waitUntilExit()
                try check(child.terminationStatus==10,"actual SQLite shared read lock survives "+point.rawValue)
                try check(claims.load(accountKey:account)==anchor,"no witness publication inside read barrier")
                observed.insert(point.rawValue)
            }
        })
        try check(recovered.captureCurrent().account.balance==499 && observed.count==3,"real three-phase recovery barrier executed")
        try check(heads(recovered)==unchanged,"blocked raw writers did not change canonical DB heads")
    }
    static func processControls() throws {
        print("STEP actual two-process CAS and namespace commit-to-witness barrier");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let (store,claims)=try initialize(root),revision=try store.library().revision
        let a=try spawn(["--child-race",root.path,String(revision),"a"]),b=try spawn(["--child-race",root.path,String(revision),"b"])
        try waitFile(root.appendingPathComponent("ready-a"));try waitFile(root.appendingPathComponent("ready-b"));try Data().write(to:root.appendingPathComponent("go"));a.waitUntilExit();b.waitUntilExit()
        try check([a.terminationStatus,b.terminationStatus].filter{$0==0}.count==1 && [a.terminationStatus,b.terminationStatus].allSatisfy{[0,10,11].contains($0)},"exact one two-process CAS winner")
        try check(store.library().balance==499 && store.library().revision==revision+1,"one actual process debit")
        let before=try store.library(),anchor=try claims.load(accountKey:account),held=try spawn(["--child-hold",root.path,String(before.revision)])
        try waitFile(root.appendingPathComponent("holding"));try reject(.busy,{_ = try store.library()},"namespace flock held across actual committed head before witness")
        try check(claims.load(accountKey:account)==anchor,"child has not advanced witness")
        try Data().write(to:root.appendingPathComponent("release"));held.waitUntilExit();try check(held.terminationStatus==0 && store.library().balance==498,"original child completes one debit after release")
    }
    static func killAndRecoveryControls() throws {
        print("STEP actual helper SIGKILL at named armed/postcommit windows (not hardware/power-loss proof)");fflush(stdout)
        func kill(_ child:Process,_ root:URL) throws {try waitFile(root.appendingPathComponent("kill-ready"));try check(Darwin.kill(child.processIdentifier,SIGKILL)==0,"send SIGKILL to own fixture helper");child.waitUntilExit();try check(child.terminationReason == .uncaughtSignal && child.terminationStatus==SIGKILL,"actual SIGKILL completion")}
        for point in [SQLiteStoreFaultPoint.afterClaimAdd,.genesisWriteArmed,.afterGenesisCommit] {
            let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let claims=try S2Claims(directory:subdirectory(root,"claims")),child=try spawn(["--child-kill-genesis",root.path,point.rawValue])
            try waitFile(root.appendingPathComponent("kill-ready"));let original=try claims.load(accountKey:account)
            try kill(child,root);let store=try make(root,claims:claims),result=try store.library()
            try check(result.balance==500 && result.ledger.count==1 && claims.load(accountKey:account)?.genesisID==original?.genesisID,"same original genesis after actual kill "+point.rawValue)
        }
        for point in [SQLiteStoreFaultPoint.headWriteArmed,.afterHeadCommit,.beforeWitnessUpdate,.afterWitnessUpdate] {
            let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let(store,claims)=try initialize(root),before=try store.captureCurrent(),child=try spawn(["--child-kill-load",root.path,point.rawValue,String(before.account.revision)])
            try kill(child,root)
            let fresh=try make(root,claims:claims),observed=try fresh.captureCurrent(),committed=point != .headWriteArmed
            try check(observed.account.balance==(committed ? 499:500),"actual killed Load old-or-new wallet "+point.rawValue)
            try check(SQLiteUncertainAttempt.load(source:before,target:before.currentReference!).proves(observed),"exact old/original successor proof after actual killed Load")
            try check(observed.account.ledger.count==(committed ? 2:1),"no second debit/grant after killed response")
        }
        for point in [SQLiteStoreFaultPoint.candidateWriteArmed,.afterCandidateCommit] {
            let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let(store,claims)=try initialize(root),before=try store.captureCurrent(),record=before.currentRecord!
            let prepared=try store.preflight(capture:before,action:.saveCareer,careerID:career,input:.object(["original":.string("kill-stage")]),result:record);_ = try store.reservePrepared(prepared,authorize:{})
            let child=try spawn(["--child-kill-stage",root.path,point.rawValue]);try kill(child,root)
            let fresh=try make(root,claims:claims),pending=try fresh.captureCurrent()
            try check(pending.account.pending==prepared.command && pending.account.balance==500,"killed stage keeps original reservation/input")
            try check(pending.stagedRecord==(point == .afterCandidateCommit ? record:nil),"candidate old-or-new immutable presence "+point.rawValue)
            let recovery=try fresh.preflightRecovery(capture:pending,result:record);try fresh.stagePrepared(recovery,authorize:{});_ = try fresh.finish(recovery.command)
            try check(fresh.resumeCurrent()==record && fresh.library().ledger.count==1,"original candidate recovery no reroll/debit/regrant")
        }
    }
    static func metadataControls() throws {
        print("STEP fixed packed public metadata parser/identity negatives; no synthetic iOS protection positive");fflush(stdout)
        func append<T>(_ value:T,_ data:inout Data){var copy=value;withUnsafeBytes(of:&copy){data.append(contentsOf:$0)}}
        let size=LocalSQLiteConnection.protectionAttributeBufferSize,mask=LocalSQLiteConnection.protectionAttributeMask
        var bytes=Data();append(UInt32(size),&bytes);append(mask,&bytes);for _ in 0..<4{append(UInt32(0),&bytes)};append(dev_t(123),&bytes);append(UInt64(456),&bytes);append(UInt32(789),&bytes)
        let parsed=try LocalSQLiteConnection.decodeProtectionMetadata(bytes)
        try check(parsed.device==123 && parsed.fileID==456 && parsed.protectionClass==789,"parser numeric fields only; values are not a real protection class observation")
        for count in [0,1,size-1,size+1] {var bad=Data(bytes.prefix(count));if count>size{bad.append(0)};try rejectAny({_ = try LocalSQLiteConnection.decodeProtectionMetadata(bad)},"truncated/extra packed metadata")}
        for offset in [0,4,8,12,16,20,size-4] {var bad=bytes;bad.replaceSubrange(offset..<(offset+4),with:Data(repeating:0,count:4));if [8,12,16,20].contains(offset){bad[offset]=1};try rejectAny({_ = try LocalSQLiteConnection.decodeProtectionMetadata(bad)},"length/mask/unrequested group/zero class")}
        var before=stat();before.st_dev=parsed.device;before.st_ino=ino_t(parsed.fileID);before.st_uid=getuid();before.st_mode=S_IFREG|0o600
        try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:before,after:before,expectedDirectoryClass:789);checks += 1
        var wrong=before;wrong.st_ino += 1;try rejectAny({try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:before,after:wrong,expectedDirectoryClass:789)},"inode replacement")
        wrong=before;wrong.st_dev += 1;try rejectAny({try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:before,after:wrong,expectedDirectoryClass:789)},"device replacement")
        wrong=before;wrong.st_mode=S_IFLNK|0o600;try rejectAny({try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:wrong,after:wrong,expectedDirectoryClass:789)},"symlink metadata")
        wrong=before;wrong.st_mode=S_IFREG|0o644;try rejectAny({try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:wrong,after:wrong,expectedDirectoryClass:789)},"nonprivate metadata")
        try rejectAny({try LocalSQLiteConnection.requireProtectionIdentity(parsed,before:before,after:before,expectedDirectoryClass:790)},"class mismatch")
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let file=root.appendingPathComponent("game.sqlite")
        try rejectAny({_ = try LocalSQLiteConnection.pathProtectionMetadata(atTrustedFile:file,expectedDirectoryClass:1)},"missing actual file")
        let target=root.appendingPathComponent("target");try Data([1]).write(to:target);try FileManager.default.createSymbolicLink(at:file,withDestinationURL:target)
        try rejectAny({_ = try LocalSQLiteConnection.pathProtectionMetadata(atTrustedFile:file,expectedDirectoryClass:1)},"actual symlink path")
        try FileManager.default.removeItem(at:file);try Data([1]).write(to:file);guard chmod(file.path,0o644)==0 else{throw Failure.failed("chmod")}
        try rejectAny({_ = try LocalSQLiteConnection.pathProtectionMetadata(atTrustedFile:file,expectedDirectoryClass:1)},"actual nonprivate file")
        try check(chmod(file.path,0o600)==0,"private metadata fixture")
        try rejectAny({_ = try LocalSQLiteConnection.pathProtectionMetadata(atTrustedFile:file,expectedDirectoryClass:0)},"no zero/default protection class")
        try rejectAny({_ = try LocalSQLiteConnection.pathProtectionMetadata(atTrustedFile:file,expectedDirectoryClass:Int32.max)},"actual checked public path syscall cannot certify arbitrary expected class; unsupported/missing/mismatch fails closed")
        // macOS does not supply a verified Complete directory class; no fake positive syscall result.
    }
    static func bounds() throws {
        print("STEP actual S2 preflight field/reference/compound/revision bounds (separate from shared codec caps)");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let(store,claims)=try initialize(root),source=try store.captureCurrent(),originalHeads=try heads(store),anchor=try claims.load(accountKey:account),tiny=try tinyRecord()
        func padded(_ value:LocalJSONValue,cap:Int) throws -> LocalJSONValue {var fields=value.object!;fields["padding"] = .string("");let overhead=try LocalJSONValue.object(fields).encoded().count;fields["padding"] = .string(String(repeating:"x",count:cap-overhead));return .object(fields)}
        let worldValue=try padded(tiny.world.state,cap:LocalCareerRecord.worldLimit),report=try padded(.object([:]),cap:LocalCareerRecord.reportLimit),compact=try padded(.object([:]),cap:LocalCareerRecord.compactLimit),detail=try padded(.object([:]),cap:LocalCareerRecord.detailLimit)
        let worst=try LocalCareerRecord(careerID:career,name:String(repeating:"n",count:128),world:LocalWorldState(state:worldValue),selection:detail,report:report,compact:compact,weekly:detail)
        let prepared=try store.preflight(capture:source,action:.saveCareer,careerID:career,input:.object([:]),result:worst)
        try check(prepared.candidateByteCount<LocalSQLiteGameStore.blobLimit,"compound S2 candidate fits unchanged32MiB writer/reader cap")
        print("MEASURE actual S2 maximum-field compound candidate=\(prepared.candidateByteCount) world=\(try worldValue.encoded().count) report=\(try report.encoded().count) compact=\(try compact.encoded().count) eachDetail=\(try detail.encoded().count)")
        for (label,value,cap) in [("report",report,LocalCareerRecord.reportLimit),("compact",compact,LocalCareerRecord.compactLimit),("selection",detail,LocalCareerRecord.detailLimit),("weekly",detail,LocalCareerRecord.detailLimit)] {
            var fields=value.object!;fields["padding"] = .string(fields["padding"]!.string!+"x")
            try reject(.unsupportedSize,{_ = try LocalCareerRecord(careerID:career,name:tiny.name,world:tiny.world,selection:label=="selection" ? .object(fields):nil,report:label=="report" ? .object(fields):nil,compact:label=="compact" ? .object(fields):nil,weekly:label=="weekly" ? .object(fields):nil)},label+" one-byte-over constructor before S2 admission")
            try check(value.encoded().count==cap,"exact field cap "+label)
        }
        var over=worldValue.object!;over["padding"] = .string(over["padding"]!.string!+"x")
        try rejectAny({_ = try LocalWorldState(state:.object(over))},"world one-byte-over immutable value constructor")
        let reference=try tinyRecord(club:String(repeating:"c",count:4096));_ = try store.preflight(capture:source,action:.saveCareer,careerID:career,input:.object([:]),result:reference)
        for size in [0,4097] {let bad=try tinyRecord(club:String(repeating:"c",count:size));try reject(.corrupt,{_ = try store.preflight(capture:source,action:.saveCareer,careerID:career,input:.object([:]),result:bad)},"reference club bound at actual S2 preflight")}
        try reject(.invalidInput,{_ = try LocalCareerRecord(careerID:career,name:String(repeating:"n",count:129),world:tiny.world)},"name128+1 before S2 acceptance")
        try check(heads(store)==originalHeads && claims.load(accountKey:account)==anchor && store.captureCurrent().account.pending==nil,"all field/reference/compound preflights no SQL/claim/ledger changes")
        // Controlled valid canonical revision ceiling, not a claim to have played 9e15 actions.
        let ceilingRoot=try directory();defer{try? FileManager.default.removeItem(at:ceilingRoot)};let ceilingClaims=try S2Claims(directory:subdirectory(ceilingRoot,"claims")),ceiling=try make(ceilingRoot,claims:ceilingClaims)
        try FileManager.default.createDirectory(at:ceiling.databaseURL.deletingLastPathComponent(),withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        let originalDB=try LocalSQLiteConnection(atTrustedURL:store.databaseURL,creationPolicy:.readOnlyExisting,protection:.temporaryTestPOSIX)
        let row=try originalDB.head(.current)!,ref=source.currentReference!,blob=try originalDB.career(ref.blobKey)!,oldClaim=try claims.load(accountKey:account)!;try originalDB.close()
        var head=try LocalSQLiteHeadCodec.decode(row);head.revision=LocalStoreCodec.maximumRevision;head.previousRevision=head.revision-1;head.previousHash=String(repeating:"d",count:64)
        let encoded=try LocalSQLiteHeadCodec.row(head),db=try LocalSQLiteConnection(atTrustedURL:ceiling.databaseURL,creationPolicy:.createNew,protection:.temporaryTestPOSIX)
        try db.withImmediateTransaction{try db.insertMetadata(accountKey:account,genesisID:oldClaim.genesisID);try db.insertHead(encoded);try db.storeImmutable(blob)};try db.close()
        let initializing=try LocalAccountClaim(accountKey:account,genesisID:oldClaim.genesisID,phase:.initializing,revision:0,headHash:nil);try ceilingClaims.addInitializing(initializing)
        try ceilingClaims.replace(expected:initializing,with:LocalAccountClaim(accountKey:account,genesisID:oldClaim.genesisID,phase:.ready,revision:head.revision,headHash:encoded.hash))
        let ceilingBefore=try ceiling.captureCurrent(),ceilingHead=try heads(ceiling),ceilingAnchor=try ceilingClaims.load(accountKey:account)
        try reject(.revisionExhausted,{_ = try ceiling.reserve(action:.createCareer,careerID:UUID().uuidString.lowercased(),expectedRevision:head.revision,input:.object([:]))},"raw reserve revision exhaustion")
        try reject(.invalidInput,{_ = try ceiling.preflight(capture:ceilingBefore,action:.saveCareer,careerID:career,input:.object([:]),result:tiny)},"legacy matching prepared revision guard")
        try reject(.revisionExhausted,{_ = try ceiling.preflightLoad(capture:ceilingBefore,careerID:career)},"paid Load revision ceiling")
        try check(heads(ceiling)==ceilingHead && ceilingClaims.load(accountKey:account)==ceilingAnchor,"revision ceiling no SQL/claim/wallet changes")
    }
    static func headLimit() throws {
        print("STEP bounded actual S2 reference growth until shared prospective head admission rejects; no synthetic invalid profile");fflush(stdout)
        let root=try directory();defer{try? FileManager.default.removeItem(at:root)};let(store,claims)=try initialize(root)
        var stopped=false
        for i in 1...400 {
            let id=String(format:"30000000-0000-4000-8000-%012lld",Int64(i)),record=try tinyRecord(id:id,club:String(repeating:"c",count:4096)),capture=try store.captureCurrent(),before=try heads(store),anchor=try claims.load(accountKey:account)
            let prepared:SQLitePreparedCommit
            do{prepared=try store.preflight(capture:capture,action:.createCareer,careerID:id,input:.object(["storage_test_only":.bool(true)]),result:record)}
            catch LocalStoreFailure.unsupportedSize {
                try check(heads(store)==before && claims.load(accountKey:account)==anchor && store.captureCurrent().account.pending==nil,"prospective head overflow rejected BEFORE reserve/candidate/wallet changes")
                try check(before[.current]!.canonical.count<=LocalSQLiteGameStore.headLimit,"last actual head remains within1MiB")
                print("MEASURE actual S2 head admission stopped at existingCareers=\(capture.account.careers.count) wrappedCurrentBytes=\(before[.current]!.canonical.count); new actual record preflight unsupportedSize")
                stopped=true;break
            }
            _ = try store.reservePrepared(prepared,authorize:{});try store.stagePrepared(prepared,authorize:{});_ = try store.finish(prepared.command)
        }
        try check(stopped,"bounded400 genuine storage creations reach head limit")
        try check(store.library().balance==500 && store.library().ledger.count==1,"head-bound trace creates free careers, never charges/regrants")
    }
    static func main() throws {
        setbuf(stdout,nil);if try child(CommandLine.arguments){return}
        let bundle=try GameDataBundle(fileURL:URL(fileURLWithPath:CommandLine.arguments[1]))
        let mode=CommandLine.arguments.count>2 ? CommandLine.arguments[2]:"--all"
        switch mode {
        case "--basic":try basics();try physicalRootControls();try finalDatabaseSymlinkControls();try metadataControls();try authorityControls();try failuresAndBarriers()
        case "--differential":try SQLiteStoreDifferentialTests.trace(bundle:bundle)
        case "--faults":try failuresAndBarriers();try sameInstanceConcurrency();try barrierReadLockControls();try processControls();try killAndRecoveryControls()
        case "--wallet":try walletAndLimits()
        case "--bounds":try bounds()
        case "--head-limit":try headLimit()
        case "--all":try basics();try physicalRootControls();try finalDatabaseSymlinkControls();try metadataControls();try authorityControls();try SQLiteStoreDifferentialTests.trace(bundle:bundle);try failuresAndBarriers();try sameInstanceConcurrency();try barrierReadLockControls();try processControls();try killAndRecoveryControls();try walletAndLimits();try bounds();try headLimit()
        default:throw Failure.failed("unknown native test mode")
        }
        print("PASS S2 \(mode) \(checks) checks; only this mode executed. Injected disposable claims/unselected backend; no selected integration, device protection or power-loss proof.")
    }
}
