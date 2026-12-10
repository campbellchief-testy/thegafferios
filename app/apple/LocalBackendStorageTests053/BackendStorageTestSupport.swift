import Foundation
import Darwin
import SQLite3

/// TEST SOURCES ONLY. No Keychain provider is instantiated/called; no real profile or live receipt is created.
enum Storage053 {
    enum Failure:Error {case assertion(String),injected}
    static var assertions=0
    static let account=String(repeating:"a",count:64)
    static let career="20000000-0000-4000-8000-000000000001"
    static let second="20000000-0000-4000-8000-000000000002"
    static func check(_ value:@autoclosure()throws->Bool,_ label:String)throws {
        guard try value()else{throw Failure.assertion(label)};assertions+=1
    }
    static func reject(_ label:String,accept:(Error)->Bool = {_ in true},_ body:()throws->Void)throws {
        do{try body()}catch{try check(accept(error),label+" exact error: "+String(describing:error));return}
        throw Failure.assertion("Unexpected acceptance: "+label)
    }
    static func stale(_ error:Error)->Bool {(error as? LocalStoreFailure) == .staleRevision}
    static func conflict(_ error:Error)->Bool {guard let e=error as? LocalBackendFailure else{return false};if case .conflict=e{return true};return false}
    static func unfinished(_ error:Error)->Bool {guard let e=error as? LocalLegacyContinuation.Failure else{return false};if case .unfinishedContinuation=e{return true};return false}
    static func originalRecovery(_ error:Error)->Bool {guard let e=error as? LocalLegacyContinuation.Failure else{return false};if case .originalRecoveryRequired=e{return true};return false}
    static func bytes(_ record:LocalCareerRecord)throws->Data {try LocalStoreCodec.bytes(record.json,maximumBytes:LocalSQLiteGameStore.blobLimit)}
    static func physical(_ path:String)throws->String {guard let p=realpath(path,nil)else{throw Failure.assertion("physical path")};defer{free(p)};return String(cString:p)}
    static func temporary(copied:Bool=false)throws->URL {
        let base=try physical(NSTemporaryDirectory()),url=URL(fileURLWithPath:base,isDirectory:true).appendingPathComponent((copied ? "gaffer-sqlite-import044-":"gaffer-backend-storage053-")+UUID().uuidString.lowercased(),isDirectory:true)
        try FileManager.default.createDirectory(at:url,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        try check(url.path.hasPrefix(base+"/") && url.path == physical(url.path),"disposable physical root")
        return url
    }
    static func remove(_ root:URL) {
        // Never accept caller-selected paths for deletion, even in the future test executable.
        guard let tmp=try? physical(NSTemporaryDirectory()),root.path.hasPrefix(tmp+"/"),root.lastPathComponent.hasPrefix("gaffer-backend-storage053-") || root.lastPathComponent.hasPrefix("gaffer-sqlite-import044-")else{return}
        try? FileManager.default.removeItem(at:root)
    }
    final class Claims:LocalAccountClaimStore {
        private var data:Data?
        private let mutex=NSRecursiveLock()
        var failBefore=false,failAfter=false
        func load(accountKey:String)throws->LocalAccountClaim? {mutex.lock();defer{mutex.unlock()};guard accountKey==Storage053.account else{throw LocalStoreFailure.claimUnavailable};return try data.map{try LocalAccountClaim(data:$0)}}
        func addInitializing(_ claim:LocalAccountClaim)throws {mutex.lock();defer{mutex.unlock()};guard data==nil,claim.origin == .file,claim.phase == .initializing,claim.accountKey==Storage053.account else{throw LocalStoreFailure.claimUnavailable};data=try claim.json.encoded(maximumBytes:4096)}
        func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {
            mutex.lock();defer{mutex.unlock()}
            if failBefore{failBefore=false;throw Failure.injected}
            guard try load(accountKey:expected.accountKey)==expected,next.accountKey==expected.accountKey,next.genesisID==expected.genesisID,next.origin==expected.origin,next.sqliteAnchor==expected.sqliteAnchor,next.phase == .ready,next.revision>expected.revision else{throw LocalStoreFailure.claimUnavailable}
            data=try next.json.encoded(maximumBytes:4096)
            if failAfter{failAfter=false;throw Failure.injected}
        }
        func exported()throws->Data {mutex.lock();defer{mutex.unlock()};guard let data else{throw LocalStoreFailure.uninitialized};return data}
        /// Syntax-only malformed/foreign-origin negative fixtures; never used as a live proof/role.
        func replaceFixtureData(_ value:Data){mutex.lock();defer{mutex.unlock()};data=value}
    }
    final class Fault {
        var point:SQLiteStoreFaultPoint?
        var skip=0
        func call(_ actual:SQLiteStoreFaultPoint)throws {if actual==point{if skip>0{skip-=1;return};point=nil;throw Failure.injected}}
    }
    struct Assets {
        let repo:URL,bootstrap:LocalBackendBootstrap
        init(repo:URL)throws {
            self.repo=repo
            bootstrap=try LocalBackendBootstrap(manifestData:Data(contentsOf:repo.appendingPathComponent("app/apple/LocalBackendBootstrap037/BackendRules-v1.json")),worldData:Data(contentsOf:repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json")),countryData:Data(contentsOf:repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/countries-v1.json")))
        }
        func selection(_ world:LocalWorldState)throws->LocalMatchSelection {
            var copy=world
            let human=try LocalOwnedMatchSummary.integer(world.state["human_club_key"],0)
            guard let key=Int(exactly:human),var raw=try LocalSeasonSelection.selection(world:&copy,clubKey:key).object else{throw Failure.assertion("actual selection shape")}
            if raw["individual_tactics"] == .array([]){raw["individual_tactics"] = .object([:])}
            guard raw["individual_tactics"]?.object != nil else{throw Failure.assertion("unexpected source individual tactics")}
            raw["planned_substitutions"] = .array([]);raw["user_controlled"] = .bool(true);raw["compact_frames"] = .bool(true)
            return try LocalBackendOperationCodec.selection(.object(raw))
        }
    }
    final class Harness {
        let root:URL,claims:Claims,fault:Fault,assets:Assets
        var store:LocalSQLiteGameStore,authority:LocalBackendAuthority
        init(_ assets:Assets)throws {
            let newRoot=try temporary(),newClaims=Claims(),newFault=Fault()
            let newStore=try LocalSQLiteGameStore(root:newRoot,accountKey:account,claims:newClaims,protection:.temporaryTestPOSIX,fault:newFault.call)
            let newAuthority=try assets.bootstrap.makeAuthority(store:newStore)
            self.assets=assets;root=newRoot;claims=newClaims;fault=newFault;store=newStore;authority=newAuthority
            _=try newStore.openAccount()
        }
        func close(){remove(root)}
        func reopen()throws {store=try LocalSQLiteGameStore(root:root,accountKey:account,claims:claims,protection:.temporaryTestPOSIX,fault:fault.call);authority=try assets.bootstrap.makeAuthority(store:store)}
        func create(id:String=Storage053.career,name:String="Separate career label",club:String="Liverpool",seed:Int64=18241)throws->LocalBackendReply {
            let rev=try store.library().revision,op=try LocalBackendOperationCodec.operationKey(careerID:id,reservedRevision:rev+1)
            return try authority.createNamed(careerID:id,operationID:op,expectedAccountRevision:rev,seed:seed,careerName:name,clubName:club,country:"England",authorize:{})
        }
        func perform(_ request:LocalBackendRequest,id:String=Storage053.career)throws->LocalBackendReply {
            let revision=try store.library().revision
            return try authority.perform(careerID:id,operationID:LocalBackendOperationCodec.operationKey(careerID:id,reservedRevision:revision+1),expectedAccountRevision:revision,request:request,authorize:{})
        }
        func named(_ name:String,id:String=Storage053.career)throws->LocalBackendReply {
            let revision=try store.library().revision
            return try authority.saveNamed(careerID:id,operationID:LocalBackendOperationCodec.operationKey(careerID:id,reservedRevision:revision+1),expectedAccountRevision:revision,slotName:name,authorize:{})
        }
        /// Canonical DB semantics, not raw inode/page/Keychain bytes. All handles close before next Store entry.
        func evidence()throws->String {try Storage053.evidence(store:store,claimData:claims.exported())}
        func unchanged(_ label:String,accept:(Error)->Bool = {_ in true},_ body:()throws->Void)throws {
            let before=try evidence();try reject(label,accept:accept,body);try check(evidence()==before,label+" head/claim/all immutable rows unchanged")
        }
    }
    static func evidence(store:LocalSQLiteGameStore,claimData:Data)throws->String {
        let db=try LocalSQLiteConnection(atTrustedURL:store.databaseURL,creationPolicy:.readOnlyExisting,protection:.temporaryTestPOSIX);defer{try? db.close()}
        return try db.withReadTransaction {
            guard let head=try db.head(.current)else{throw Failure.assertion("current head")}
            var rows:[LocalJSONValue]=[],cursor:String?
            while true {let page=try db.inventory(afterKey:cursor);if page.isEmpty{break};rows += page.map{.object(["key":.string($0.key),"hash":.string($0.hash),"bytes":.integer($0.byteCount)])};cursor=page.last!.key}
            return try GameDataBundle.hash(LocalStoreCodec.bytes(.object(["head":.string(head.hash),"predecessor":try db.head(.predecessor).map{.string($0.hash)} ?? .null,"claim":.string(GameDataBundle.hash(claimData)),"blobs":.array(rows)]),maximumBytes:4*1024*1024))
        }
    }
    /// Fixed TEST-ONLY corruption fixture. Called only after all Store calls returned/closed their handles.
    /// No caller SQL, bytes, root option, production seam or real account/Keychain provider is accepted.
    static func corruptReferencedCandidateAfterWarmReturn(_ harness:Harness,reference:LocalCareerReference)throws {
        let tmp=try physical(NSTemporaryDirectory()),root=harness.root,url=harness.store.databaseURL
        guard root.path.hasPrefix(tmp+"/"),root.lastPathComponent.hasPrefix("gaffer-backend-storage053-"),
              root.path == (try physical(root.path)),url.deletingLastPathComponent().lastPathComponent == "gaffer-sqlite-"+account,
              url.deletingLastPathComponent().deletingLastPathComponent().path == root.path,
              url.lastPathComponent == "game.sqlite",url.path == (try physical(url.path)) else{throw Failure.assertion("test corruption root")}
        var db:OpaquePointer?
        guard sqlite3_open_v2(url.path,&db,SQLITE_OPEN_READWRITE|SQLITE_OPEN_NOFOLLOW,nil)==SQLITE_OK,let db else {
            if let db{sqlite3_close(db)};throw Failure.assertion("test corruption open")
        }
        var closed=false
        defer{if !closed{sqlite3_close(db)}}
        try reference.blobKey.withCString { key in
            var statement:OpaquePointer?
            // Preserve the stored digest/reference, but replace actual immutable bytes with a different nonempty BLOB.
            guard sqlite3_prepare_v2(db,"UPDATE career_blobs SET canonical=X'00' WHERE blob_key=?",-1,&statement,nil)==SQLITE_OK,let statement else{throw Failure.assertion("fixed corruption prepare")}
            defer{sqlite3_finalize(statement)}
            guard sqlite3_bind_text(statement,1,key,-1,nil)==SQLITE_OK,sqlite3_step(statement)==SQLITE_DONE,sqlite3_changes(db)==1 else{throw Failure.assertion("fixed corruption update")}
        }
        // withCString has exited and its statement-finalize defer has completed before this successful close.
        guard sqlite3_close(db)==SQLITE_OK else{throw Failure.assertion("fixed corruption close")}
        closed=true
    }
    static func archiveDigest(_ root:URL)throws->String {
        let folder=root.appendingPathComponent(account,isDirectory:true)
        let names=try FileManager.default.contentsOfDirectory(atPath:folder.path).filter{$0=="account.json" || $0=="predecessor.json" || $0.hasPrefix("career-") && $0.hasSuffix(".json")}.sorted()
        let entries=try names.map{name->LocalJSONValue in let data=try Data(contentsOf:folder.appendingPathComponent(name));return .object(["name":.string(name),"sha256":.string(GameDataBundle.hash(data)),"bytes":.integer(Int64(data.count))])}
        return try GameDataBundle.hash(LocalJSONValue.array(entries).encoded())
    }
    struct Legacy {
        let root:URL,claims:Claims,file:LocalGameStore,record:LocalCareerRecord
        let derivedExpiredKey:Int?
        func dispose(){remove(root)}
    }
    static func legacy(_ assets:Assets,postMatch:Bool=false,deriveExpiry:Bool=false)throws->Legacy {
        let root=try temporary(copied:true),claims=Claims(),file=try LocalGameStore(root:root,accountKey:account,claims:claims)
        _=try file.openAccount()
        var record=try LocalCareerRecord(careerID:career,name:"Original V1 label",world:assets.bootstrap.factory.create(baseSeed:18241,humanClubName:"Liverpool",country:"England"))
        var command=try file.reserve(action:.createCareer,careerID:career,expectedRevision:file.library().revision,input:.object(["native_test_fixture":.string("real factory V1")]))
        try file.stage(record,for:command);_=try file.finish(command)
        if postMatch {
            let played=try LocalFirstFriendly.play(world:record.world,selection:assets.selection(record.world),mode:.full,catalogue:assets.bootstrap.catalogue)
            record=try LocalCareerRecord(careerID:career,name:record.name,world:played.world,selection:LocalGameAction.selectionJSON(assets.selection(record.world)),report:played.report,compact:played.compact,continuation:.matchPresentation)
            command=try file.reserve(action:.playFirstFriendly,careerID:career,expectedRevision:file.library().revision,input:.object(["native_test_fixture":.string("real friendly V1")]))
            try file.stage(record,for:command);_=try file.finish(command)
        }
        var derivedKey:Int?
        if deriveExpiry {
            guard postMatch,var state=record.world.state.object,var players=state["players"]?.array,let index=players.firstIndex(where:{$0["club_key"]==state["human_club_key"] && ($0["age"]?.integer ?? 0)>=18}),var player=players[index].object,var contract=player["contract"]?.object else{throw Failure.assertion("derived expiry source")}
            derivedKey=Int(player["player_key"]!.integer!);contract["expires_tick"] = state["calendar"]!["contract_tick"]!;player["contract"] = .object(contract);players[index] = .object(player);state["players"] = .array(players)
            record=try LocalContinuationRules.replacing(record,world:LocalWorldState(state:.object(state)),continuation:record.continuation)
            try LocalContinuationRules.validate(record)
            command=try file.reserve(action:.saveCareer,careerID:career,expectedRevision:file.library().revision,input:.object(["native_test_fixture":.string("explicit derived expired senior from real post-match")]))
            try file.stage(record,for:command);_=try file.finish(command)
        }
        return Legacy(root:root,claims:claims,file:file,record:record,derivedExpiredKey:derivedKey)
    }
}
