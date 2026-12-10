#if DEBUG && targetEnvironment(simulator) && GAFFER_BACKEND_DEVELOPMENT_HOST
import Foundation
import Darwin

internal enum BackendDevelopmentFailure:Error {case unavailable,corrupt,initializationRequired,originalInitializationRequired,contextInvalid,persistenceUnknown}

/// Fixed disposable files only. This DATA provider cannot supply production origin/Keychain authority.
internal enum BackendDevelopmentFiles {
    static let bundleID="uk.co.thegafferfootballgame.backend-development"
    static let accountKey=GameDataBundle.hash(Data("gaffer:backend-development-065:account:v1".utf8))
    private static let mutex=NSRecursiveLock()
    private static var observedRoot:stat?
    private static let markerName="development-root.json",claimName="development-claim.json",lockName="development.lock"
    struct Marker:Equatable {
        enum Phase:String {case initializing,ready}
        let genesisID:String,phase:Phase
        fileprivate var data:Data {get throws {try LocalJSONValue.object(["schema_version":.integer(1),"format":.string("backend-development-root-v1"),"bundle_id":.string(bundleID),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"phase":.string(phase.rawValue)]).encoded(maximumBytes:4096)}}
    }
    enum Inspection {case empty,initializing(Marker),ready(Marker)}
    static var root:URL {get throws {
        let temporary=NSTemporaryDirectory()
        guard let p=realpath(temporary,nil)else{throw BackendDevelopmentFailure.unavailable};defer{free(p)}
        return URL(fileURLWithPath:String(cString:p),isDirectory:true).appendingPathComponent("gaffer-backend-development065",isDirectory:true)
    }}
    private static func directory(_ url:URL)throws->stat {
        var s=stat();guard lstat(url.path,&s)==0,s.st_mode&S_IFMT==S_IFDIR,s.st_uid==getuid(),s.st_mode&0o077==0 else{throw BackendDevelopmentFailure.unavailable}
        guard let p=realpath(url.path,nil)else{throw BackendDevelopmentFailure.unavailable};defer{free(p)}
        guard String(cString:p)==url.path else{throw BackendDevelopmentFailure.unavailable};return s
    }
    private static func observe(_ info:stat)throws {
        if let known=observedRoot {guard same(known,info)else{throw BackendDevelopmentFailure.unavailable}}
        else{observedRoot=info}
    }
    private static func entries(_ root:URL)throws {
        let names=Set(try FileManager.default.contentsOfDirectory(atPath:root.path))
        let namespace="gaffer-sqlite-"+accountKey
        guard names.isSubset(of:[lockName,markerName,claimName,namespace])else{throw BackendDevelopmentFailure.corrupt}
        if names.contains(namespace){_=try directory(root.appendingPathComponent(namespace,isDirectory:true))}
    }
    private static func same(_ a:stat,_ b:stat)->Bool {a.st_dev==b.st_dev && a.st_ino==b.st_ino}
    private static func regular(_ fd:Int32,_ url:URL)throws {
        var f=stat(),p=stat();guard fstat(fd,&f)==0,lstat(url.path,&p)==0,same(f,p),f.st_mode&S_IFMT==S_IFREG,f.st_uid==getuid(),f.st_nlink==1,f.st_mode&0o777==0o600 else{throw BackendDevelopmentFailure.unavailable}
    }
    /// Lock order is Store namespace -> metadata. This closure NEVER calls Store/SQLite or awaits.
    private static func locked<T>(create:Bool=false,_ body:(URL,Int32)throws->T)throws->T {
        mutex.lock();defer{mutex.unlock()};let root=try self.root
        var info=stat()
        if lstat(root.path,&info) != 0 {
            guard errno==ENOENT,create,observedRoot==nil else{throw BackendDevelopmentFailure.unavailable}
            guard mkdir(root.path,0o700)==0 else{throw BackendDevelopmentFailure.unavailable}
        }
        let original=try directory(root);try observe(original)
        let dir=Darwin.open(root.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
        guard dir>=0 else{throw BackendDevelopmentFailure.unavailable};defer{Darwin.close(dir)}
        var opened=stat();guard fstat(dir,&opened)==0,same(original,opened)else{throw BackendDevelopmentFailure.unavailable}
        let path=root.appendingPathComponent(lockName),fd=Darwin.open(path.path,O_RDWR|O_NOFOLLOW|(create ? O_CREAT:0),0o600)
        guard fd>=0 else{throw BackendDevelopmentFailure.unavailable};defer{Darwin.close(fd)}
        try regular(fd,path);guard flock(fd,LOCK_EX)==0 else{throw BackendDevelopmentFailure.unavailable};defer{flock(fd,LOCK_UN)}
        guard same(original,try directory(root))else{throw BackendDevelopmentFailure.unavailable}
        try entries(root)
        let result=try body(root,dir)
        guard same(original,try directory(root))else{throw BackendDevelopmentFailure.unavailable};return result
    }
    private static func read(_ name:String,root:URL)throws->Data? {
        let path=root.appendingPathComponent(name),fd=Darwin.open(path.path,O_RDONLY|O_NOFOLLOW)
        if fd<0 {guard errno==ENOENT else{throw BackendDevelopmentFailure.unavailable};return nil}
        defer{Darwin.close(fd)};try regular(fd,path)
        var s=stat();guard fstat(fd,&s)==0,s.st_size>0,s.st_size<=4096 else{throw BackendDevelopmentFailure.corrupt}
        var data=Data(count:Int(s.st_size));let count=data.count
        let bytes=try data.withUnsafeMutableBytes{raw->Int in guard let base=raw.baseAddress else{throw BackendDevelopmentFailure.corrupt};var done=0;while done<count{let n=Darwin.read(fd,base.advanced(by:done),count-done);if n<0 && errno==EINTR{continue};guard n>0 else{throw BackendDevelopmentFailure.unavailable};done+=n};return done}
        var after=stat();guard bytes==count,fstat(fd,&after)==0,same(s,after),s.st_size==after.st_size else{throw BackendDevelopmentFailure.unavailable};try regular(fd,path);return data
    }
    private static func persist(_ name:String,data:Data,expected:Data?,root:URL,directoryFD:Int32)throws {
        guard data.count>0,data.count<=4096,try read(name,root:root)==expected else{throw BackendDevelopmentFailure.corrupt}
        let temporary=".development-"+UUID().uuidString.lowercased(),url=root.appendingPathComponent(temporary)
        var fd=Darwin.open(url.path,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0o600)
        guard fd>=0 else{throw BackendDevelopmentFailure.unavailable}
        defer{if fd>=0{Darwin.close(fd)};unlinkat(directoryFD,temporary,0)}
        try regular(fd,url)
        try data.withUnsafeBytes{raw in guard let base=raw.baseAddress else{throw BackendDevelopmentFailure.corrupt};var done=0;while done<data.count{let n=Darwin.write(fd,base.advanced(by:done),data.count-done);if n<0 && errno==EINTR{continue};guard n>0 else{throw BackendDevelopmentFailure.unavailable};done+=n}}
        guard fsync(fd)==0 else{throw BackendDevelopmentFailure.unavailable}
        let closeStatus=Darwin.close(fd);fd = -1
        guard closeStatus==0 else{throw BackendDevelopmentFailure.unavailable}
        guard try read(name,root:root)==expected else{throw BackendDevelopmentFailure.corrupt}
        guard renameat(directoryFD,temporary,directoryFD,name)==0 else{throw BackendDevelopmentFailure.persistenceUnknown}
        guard fsync(directoryFD)==0,try read(name,root:root)==data else{throw BackendDevelopmentFailure.persistenceUnknown}
    }
    private static func marker(_ root:URL)throws->Marker? {
        guard let data=try read(markerName,root:root)else{return nil}
        let value=try LocalJSONValue.decode(data,maximumBytes:4096),d=try LocalStoreCodec.object(value,keys:["schema_version","format","bundle_id","account_key","genesis_id","phase"])
        guard d["schema_version"] == .integer(1),d["format"] == .string("backend-development-root-v1"),d["bundle_id"] == .string(bundleID),d["account_key"] == .string(accountKey),let genesis=d["genesis_id"]?.string,LocalStoreCodec.isID(genesis),let raw=d["phase"]?.string,let phase=Marker.Phase(rawValue:raw)else{throw BackendDevelopmentFailure.corrupt}
        let result=Marker(genesisID:genesis,phase:phase);guard try result.data==data else{throw BackendDevelopmentFailure.corrupt};return result
    }
    private static func claim(_ root:URL,marker:Marker)throws->LocalAccountClaim? {
        guard let data=try read(claimName,root:root)else {
            guard marker.phase == .initializing,!FileManager.default.fileExists(atPath:root.appendingPathComponent("gaffer-sqlite-"+accountKey).path)else{throw BackendDevelopmentFailure.corrupt};return nil
        }
        let value=try LocalAccountClaim(data:data)
        guard value.accountKey==accountKey,value.genesisID==marker.genesisID,value.origin == .file,value.sqliteAnchor==nil,try value.json.encoded(maximumBytes:4096)==data else{throw BackendDevelopmentFailure.corrupt}
        if marker.phase == .ready{guard value.phase == .ready else{throw BackendDevelopmentFailure.corrupt}}
        return value
    }
    private static func empty(_ root:URL)throws->Bool {
        Set(try FileManager.default.contentsOfDirectory(atPath:root.path)).subtracting([lockName]).isEmpty
    }
    static func inspect()throws->Inspection {
        mutex.lock();defer{mutex.unlock()}
        let root=try self.root;var s=stat()
        if lstat(root.path,&s) != 0{guard errno==ENOENT,observedRoot==nil else{throw BackendDevelopmentFailure.unavailable};return .empty}
        try observe(directory(root))
        // A crash between mkdir and lock creation leaves an empty physical directory, never a grant.
        if try FileManager.default.contentsOfDirectory(atPath:root.path).isEmpty{return .empty}
        return try locked {root,_ in
            guard let marker=try marker(root)else{guard try empty(root)else{throw BackendDevelopmentFailure.corrupt};return .empty}
            _=try claim(root,marker:marker)
            return marker.phase == .ready ? .ready(marker):.initializing(marker)
        }
    }
    /// Called ONLY by the explicit native initialize/resume button. Root lock ends before any Store call.
    static func prepareOriginal(resume:Bool,authorize:()throws->Void)throws->Marker {
        try authorize()
        return try locked(create:!resume){root,dir in
            try authorize()
            if let existing=try marker(root){guard resume else{throw BackendDevelopmentFailure.originalInitializationRequired};_=try claim(root,marker:existing);return existing}
            guard !resume,try empty(root)else{throw BackendDevelopmentFailure.corrupt}
            let original=Marker(genesisID:UUID().uuidString.lowercased(),phase:.initializing)
            try persist(markerName,data:original.data,expected:nil,root:root,directoryFD:dir);return original
        }
    }
    static func finishOriginal(_ original:Marker,capture:SQLiteStoreCapture,authorize:()throws->Void)throws->Marker {
        try authorize()
        return try locked {root,dir in
            guard let current=try marker(root),current.genesisID==original.genesisID,let claim=try claim(root,marker:current),claim.phase == .ready,claim.revision==capture.account.revision,claim.headHash != nil,capture.draftScope==GameDataBundle.hash(Data(("local-ui-drafts:v1|"+original.genesisID).utf8)) else{throw BackendDevelopmentFailure.corrupt}
            if current.phase == .ready{return current}
            guard capture.account.revision==1,capture.account.balance==500,capture.account.careers.isEmpty,capture.account.pending==nil,capture.pendingCleanup==nil else{throw BackendDevelopmentFailure.corrupt}
            let ready=Marker(genesisID:original.genesisID,phase:.ready);try authorize();try persist(markerName,data:ready.data,expected:current.data,root:root,directoryFD:dir);return ready
        }
    }
    static func loadClaim(account:String)throws->LocalAccountClaim? {
        guard account==accountKey else{throw BackendDevelopmentFailure.corrupt}
        return try locked {root,_ in guard let marker=try marker(root)else{throw BackendDevelopmentFailure.initializationRequired};return try claim(root,marker:marker)}
    }
    static func addClaim(_ added:LocalAccountClaim)throws {
        try locked {root,dir in
            guard let marker=try marker(root),marker.phase == .initializing,added.accountKey==accountKey,added.genesisID==marker.genesisID,added.phase == .initializing,added.revision==0,added.headHash==nil,added.origin == .file,added.sqliteAnchor==nil,try claim(root,marker:marker)==nil else{throw BackendDevelopmentFailure.corrupt}
            try persist(claimName,data:added.json.encoded(maximumBytes:4096),expected:nil,root:root,directoryFD:dir)
        }
    }
    static func replaceClaim(expected:LocalAccountClaim,next:LocalAccountClaim)throws {
        try locked {root,dir in
            guard let marker=try marker(root),try claim(root,marker:marker)==expected,expected.accountKey==accountKey,next.accountKey==expected.accountKey,next.genesisID==expected.genesisID,next.genesisID==marker.genesisID,expected.origin == .file,next.origin == .file,expected.sqliteAnchor==nil,next.sqliteAnchor==nil,next.phase == .ready,next.revision>expected.revision else{throw BackendDevelopmentFailure.corrupt}
            if expected.phase == .initializing{guard next.revision==1 else{throw BackendDevelopmentFailure.corrupt}}
            try persist(claimName,data:next.json.encoded(maximumBytes:4096),expected:expected.json.encoded(maximumBytes:4096),root:root,directoryFD:dir)
        }
    }
}
internal final class BackendDevelopmentClaims:LocalAccountClaimStore {
    func load(accountKey:String)throws->LocalAccountClaim? {try BackendDevelopmentFiles.loadClaim(account:accountKey)}
    func addInitializing(_ claim:LocalAccountClaim)throws {try BackendDevelopmentFiles.addClaim(claim)}
    func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {try BackendDevelopmentFiles.replaceClaim(expected:expected,next:next)}
}
#else
#error("BackendDevelopmentClaims requires DEBUG Simulator development target only")
#endif
