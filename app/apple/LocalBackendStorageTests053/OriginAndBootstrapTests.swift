import Foundation
import Darwin

enum OriginAndBootstrapTests053 {
    typealias T=Storage053
    /// A DATA mock cannot become the actual final production Keychain role. No live methods execute.
    final class RefusingOriginRole:LocalAccountOriginClaimStore {
        let data=T.Claims();var reads=0,transitions=0
        func load(accountKey:String)throws->LocalAccountClaim? {reads+=1;return try data.load(accountKey:accountKey)}
        func addInitializing(_ claim:LocalAccountClaim)throws {throw T.Failure.injected}
        func addNativeSQLiteInitializing(claim:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws {transitions+=1;throw T.Failure.injected}
        func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {throw T.Failure.injected}
        func beginSQLiteOrigin(expectedReadyFile:LocalAccountClaim,anchor:LocalSQLiteOriginAnchor,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim {transitions+=1;throw T.Failure.injected}
        func completeSQLiteOrigin(expectedSwitching:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim {transitions+=1;throw T.Failure.injected}
    }
    static func run(_ assets:T.Assets)throws {
        let ready=try LocalAccountClaim(accountKey:T.account,genesisID:"10000000-0000-4000-8000-000000000001",phase:.ready,revision:3,headHash:String(repeating:"b",count:64))
        try T.check(Set(ready.json.object!.keys)==["schema_version","account_key","genesis_id","phase","revision","head_hash"] && ready.json["schema_version"] == .integer(1),"legacy schema1 claim exact keyset")
        let pointer=try LocalCopiedStoreFormat(claim:ready).bytes,anchor=try LocalSQLiteOriginAnchor(revision:ready.revision,headHash:ready.headHash!,pointerSHA256:GameDataBundle.hash(pointer))
        let switching=try LocalAccountClaim(accountKey:T.account,genesisID:ready.genesisID,phase:.ready,revision:ready.revision,headHash:ready.headHash,origin:.switchingToSQLite,sqliteAnchor:anchor)
        let sqlite=try LocalAccountClaim(accountKey:T.account,genesisID:ready.genesisID,phase:.ready,revision:ready.revision,headHash:ready.headHash,origin:.sqlite,sqliteAnchor:anchor)
        try T.check(LocalAccountClaim(data:switching.json.encoded(maximumBytes:4096))==switching,"closed switching syntax roundtrip")
        let next=try sqlite.followingReadyHead(revision:4,headHash:String(repeating:"c",count:64))
        try T.check(next.origin == .sqlite && next.sqliteAnchor==anchor,"ordinary witness preserves immutable import anchor")
        try T.reject("switching cannot advance ordinary revision"){_=try switching.followingReadyHead(revision:4,headHash:String(repeating:"c",count:64))}
        var malformed=sqlite.json.object!;malformed.removeValue(forKey:"import_head_hash")
        try T.reject("partial origin schema never defaults file"){_=try LocalAccountClaim(data:LocalJSONValue.object(malformed).encoded(maximumBytes:4096))}
        malformed=sqlite.json.object!;malformed["origin"] = .string("future-origin")
        try T.reject("unknown origin refused"){_=try LocalAccountClaim(data:LocalJSONValue.object(malformed).encoded(maximumBytes:4096))}
        let native=try LocalAccountClaim(accountKey:T.account,genesisID:ready.genesisID,phase:.initializing,revision:0,headHash:nil,origin:.nativeSQLite)
        try T.check(native.json["schema_version"] == .integer(2) && native.sqliteAnchor==nil,"046 fresh-native origin has no invented import anchor")
        let root=try T.temporary();defer{T.remove(root)}
        let role=RefusingOriginRole()
        try T.reject("data origin role never live receipt"){_=try LocalNativeStoreDispatcher.inspect(root:root,accountKey:T.account,claims:role,authorize:{})}
        try T.check(role.reads==0 && role.transitions==0 && FileManager.default.contentsOfDirectory(atPath:root.path).isEmpty,"selector rejects fake role before claim/pointer/DB activity")
        try fileFence(assets)
        try bootstrap(assets)
    }
    static func fileFence(_ assets:T.Assets)throws {
        let old=try T.legacy(assets);defer{old.dispose()}
        let ready=try old.claims.load(accountKey:T.account)!,capture=try old.file.captureCurrent(),archive=try T.archiveDigest(old.root)
        let pointer=try LocalCopiedStoreFormat(claim:ready).bytes,anchor=try LocalSQLiteOriginAnchor(revision:ready.revision,headHash:ready.headHash!,pointerSHA256:GameDataBundle.hash(pointer))
        for origin in [LocalAccountOrigin.switchingToSQLite,.sqlite] {
            let marked=try LocalAccountClaim(accountKey:T.account,genesisID:ready.genesisID,phase:.ready,revision:ready.revision,headHash:ready.headHash,origin:origin,sqliteAnchor:anchor)
            old.claims.replaceFixtureData(try marked.json.encoded(maximumBytes:4096))
            let unavailable:(Error)->Bool={($0 as? LocalStoreFailure) == .claimUnavailable}
            try T.reject("FileStore read fenced \(origin)",accept:unavailable){_=try old.file.library()}
            try T.reject("FileStore grant fallback fenced \(origin)",accept:unavailable){_=try old.file.openAccount()}
            try T.reject("FileStore reservation fenced \(origin)",accept:unavailable){_=try old.file.reserve(action:.saveCareer,careerID:T.career,expectedRevision:ready.revision,input:.object([:]))}
            try T.reject("FileStore prepared source fenced \(origin)",accept:unavailable){_=try old.file.preflight(capture:capture,action:.saveCareer,careerID:T.career,input:.object([:]),result:old.record)}
            try T.reject("ordinary S2 constructor cannot bypass origin \(origin)",accept:unavailable){_=try LocalSQLiteGameStore(root:old.root,accountKey:T.account,claims:old.claims,protection:.temporaryTestPOSIX)}
            try T.check(T.archiveDigest(old.root)==archive && old.claims.exported()==marked.json.encoded(maximumBytes:4096),"origin fence no authoritative file/claim rewrite")
        }
        old.claims.replaceFixtureData(try ready.json.encoded(maximumBytes:4096))
        let target=old.root.appendingPathComponent("gaffer-sqlite-"+T.account,isDirectory:true)
        try FileManager.default.createDirectory(at:target,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        let targetLock=target.appendingPathComponent("account.lock");try Data().write(to:targetLock);guard chmod(targetLock.path,0o600)==0 else{throw T.Failure.assertion("lock mode")}
        let legacyFD=Darwin.open(old.root.appendingPathComponent(T.account).appendingPathComponent("account.lock").path,O_RDWR|O_NOFOLLOW),targetFD=Darwin.open(targetLock.path,O_RDWR|O_NOFOLLOW)
        guard legacyFD>=0,targetFD>=0 else{throw T.Failure.assertion("test lock open")};defer{flock(targetFD,LOCK_UN);flock(legacyFD,LOCK_UN);Darwin.close(targetFD);Darwin.close(legacyFD)}
        try LocalAccountOriginFiles.validateLocks(root:old.root,accountKey:T.account,legacy:legacyFD,target:targetFD)
        try T.reject("borrowed same descriptor is not two fixed locks"){try LocalAccountOriginFiles.validateLocks(root:old.root,accountKey:T.account,legacy:legacyFD,target:legacyFD)}
        let wrong=dup(legacyFD);guard wrong>=0 else{throw T.Failure.assertion("dup")};defer{Darwin.close(wrong)}
        try T.reject("different FD number does not prove target identity"){try LocalAccountOriginFiles.validateLocks(root:old.root,accountKey:T.account,legacy:legacyFD,target:wrong)}
        try T.check(T.archiveDigest(old.root)==archive,"pure lock validation leaves source progress exact")
    }
    static func bootstrap(_ assets:T.Assets)throws {
        let manifestURL=assets.repo.appendingPathComponent("app/apple/LocalBackendBootstrap037/BackendRules-v1.json"),worldURL=assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json"),countriesURL=assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/countries-v1.json")
        let manifest=try Data(contentsOf:manifestURL),world=try Data(contentsOf:worldURL),countries=try Data(contentsOf:countriesURL)
        try T.check(assets.bootstrap.context.fingerprint==LocalBackendBuildIdentity.payloadSHA256 && assets.bootstrap.sourceHashes.count==LocalBackendBuildIdentity.sourceCount,"actual050 strict bootstrap identity")
        for path in ["app/apple/LocalLegacyContinuation051/LocalLegacyContinuation.swift","app/apple/LocalController/LocalContinuationRules.swift","app/apple/LocalController/LocalActionPlan.swift"]{try T.check(assets.bootstrap.sourceHashes[path] != nil,"actual reached source pin \(path)")}
        var bad=manifest;bad[bad.startIndex] ^= 1
        try T.reject("manifest byte mismatch"){_=try LocalBackendBootstrap(manifestData:bad,worldData:world,countryData:countries)}
        try T.reject("country resource mismatch"){_=try LocalBackendBootstrap(manifestData:manifest,worldData:world,countryData:Data())}
        try T.reject("world resource mismatch"){_=try LocalBackendBootstrap(manifestData:manifest,worldData:Data(),countryData:countries)}
        let setup=try LocalCareerSetup.project(bundle:GameDataBundle(data:world),catalogue:assets.bootstrap.catalogue)
        try T.check(setup["leagues"]?.array?.count==5 && setup["countries"]?.array?.count==268,"actual049 setup projection closure")
    }
}
