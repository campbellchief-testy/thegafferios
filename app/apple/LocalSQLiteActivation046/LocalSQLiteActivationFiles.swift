import Foundation
import Darwin

/// Live Complete-policy I/O only. Never obtains a SQLite main/journal descriptor.
internal enum LocalSQLiteActivationFiles {
    static func completeDirectory(_ url:URL)throws {
        try LocalAccountOriginFiles.directory(url)
        #if os(iOS)
        let a=try FileManager.default.attributesOfItem(atPath:url.path)
        let protectionName=(a[.protectionKey] as? FileProtectionType)?.rawValue ?? a[.protectionKey] as? String
        guard protectionName == FileProtectionType.complete.rawValue,
              try url.resourceValues(forKeys:[.isExcludedFromBackupKey]).isExcludedFromBackup == true else{throw LocalStoreFailure.inaccessible}
        let fd=Darwin.open(url.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);guard fd>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        guard fcntl(fd,F_GETPROTECTIONCLASS)>0 else{throw LocalStoreFailure.inaccessible}
        #else
        throw LocalStoreFailure.inaccessible
        #endif
    }
    static func namespace(root:URL,name:String,create:Bool)throws->URL {
        try completeDirectory(root)
        guard !name.isEmpty,!name.contains("/"),name != ".",name != ".."else{throw LocalStoreFailure.invalidInput}
        let url=root.appendingPathComponent(name,isDirectory:true);var s=stat()
        if lstat(url.path,&s) != 0 {
            guard errno==ENOENT,create else{throw LocalStoreFailure.inaccessible}
            #if os(iOS)
            try FileManager.default.createDirectory(at:url,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700,.protectionKey:FileProtectionType.complete])
            var u=url,v=URLResourceValues();v.isExcludedFromBackup=true;try u.setResourceValues(v)
            let fd=Darwin.open(root.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);guard fd>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
            guard fsync(fd)==0 else{throw LocalStoreFailure.persistenceFailed}
            #else
            throw LocalStoreFailure.inaccessible
            #endif
        }
        try completeDirectory(url);return url
    }
    private static func lock(_ directory:URL,create:Bool)throws->Int32 {
        try completeDirectory(directory)
        #if os(iOS)
        let parent=Darwin.open(directory.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);guard parent>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(parent)}
        let protection=fcntl(parent,F_GETPROTECTIONCLASS);guard protection>0 else{throw LocalStoreFailure.inaccessible}
        let path=directory.appendingPathComponent("account.lock").path
        let fd:Int32
        if create {
            let fresh=gaffer_open_protected(path,O_RDWR|O_CREAT|O_EXCL|O_NOFOLLOW,protection,S_IRUSR|S_IWUSR)
            fd=fresh<0 && errno==EEXIST ? Darwin.open(path,O_RDWR|O_NOFOLLOW):fresh
        }else{fd=Darwin.open(path,O_RDWR|O_NOFOLLOW)}
        guard fd>=0 else{throw LocalStoreFailure.inaccessible}
        guard fcntl(fd,F_GETPROTECTIONCLASS)==protection else{Darwin.close(fd);throw LocalStoreFailure.inaccessible}
        guard flock(fd,LOCK_EX|LOCK_NB)==0 else{Darwin.close(fd);throw LocalStoreFailure.busy}
        return fd
        #else
        throw LocalStoreFailure.inaccessible
        #endif
    }
    static func withSourceLock<T>(root:URL,accountKey:String,create:Bool,_ body:(Int32)throws->T)throws->T {
        guard LocalStoreCodec.isHash(accountKey)else{throw LocalStoreFailure.invalidInput}
        let source=try namespace(root:root,name:accountKey,create:create),a=try lock(source,create:create)
        defer{flock(a,LOCK_UN);Darwin.close(a)}
        return try body(a)
    }
    static func withTargetLock<T>(root:URL,accountKey:String,legacyFD:Int32,create:Bool,_ body:(Int32)throws->T)throws->T {
        let target=try namespace(root:root,name:"gaffer-sqlite-"+accountKey,create:create),b=try lock(target,create:create)
        defer{flock(b,LOCK_UN);Darwin.close(b)}
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:accountKey,legacy:legacyFD,target:b)
        let value=try body(b)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:accountKey,legacy:legacyFD,target:b)
        return value
    }
    static func withLocks<T>(root:URL,accountKey:String,createSource:Bool,createTarget:Bool,_ body:(Int32,Int32)throws->T)throws->T {
        try withSourceLock(root:root,accountKey:accountKey,create:createSource){a in
            try withTargetLock(root:root,accountKey:accountKey,legacyFD:a,create:createTarget){b in try body(a,b)}
        }
    }
    static func requireCompleteSource(_ source:LocalCopiedDirectory044)throws {
        try completeDirectory(source.url)
        #if os(iOS)
        let fd=Darwin.open(source.url.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);guard fd>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        let protection=fcntl(fd,F_GETPROTECTIONCLASS);guard protection>0 else{throw LocalStoreFailure.inaccessible}
        for name in try source.names() {
            let f=openat(fd,name,O_RDONLY|O_NOFOLLOW);guard f>=0 else{throw LocalStoreFailure.inaccessible}
            let matches=fcntl(f,F_GETPROTECTIONCLASS)==protection;Darwin.close(f)
            guard matches else{throw LocalStoreFailure.inaccessible}
        }
        try source.recheck()
        #else
        throw LocalStoreFailure.inaccessible
        #endif
    }
    /// Borrowed locks already held. Complete JSON I/O uses the actual inherited class, never POSIX fallback.
    static func publish(_ pointer:Data,root:URL,accountKey:String,legacyFD:Int32,targetFD:Int32)throws {
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:accountKey,legacy:legacyFD,target:targetFD)
        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey));try requireCompleteSource(source)
        try source.publishFormat(pointer)
        try LocalAccountOriginFiles.requireCompletePointer(root:root,accountKey:accountKey)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:accountKey,legacy:legacyFD,target:targetFD)
    }
    static func stage(root:URL,format:LocalCopiedStoreFormat,original:LocalLegacyCopyVerifier.Snapshot,allowEmptyStaging:Bool)throws {
        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:format.accountKey)),target=try LocalAccountOriginFiles.target(root:root,accountKey:format.accountKey),url=target.appendingPathComponent("game.sqlite")
        try requireCompleteSource(source);try completeDirectory(target)
        let names=try LocalCopiedDirectory044(target).names()
        guard names.allSatisfy({["account.lock","game.sqlite","game.sqlite-journal"].contains($0)})else{throw LocalStoreFailure.corrupt}
        var info=stat();let status=lstat(url.path,&info)
        guard status==0 || (allowEmptyStaging && errno==ENOENT)else{throw LocalStoreFailure.corrupt}
        let db=try LocalSQLiteConnection(atTrustedURL:url,creationPolicy:status==0 ? .openExisting:.createNew,protection:.complete)
        do {
            try db.withImmediateTransaction {
                if try db.isLogicallyEmptyAndForeignKeysValid() {
                    guard allowEmptyStaging else{throw LocalStoreFailure.corrupt}
                    try db.insertMetadata(accountKey:format.accountKey,genesisID:format.genesisID,importRevision:format.sourceRevision,importHash:format.sourceHeadHash,migrationComplete:true)
                    try db.insertHead(original.current);if let p=original.predecessor{try db.insertHead(p)}
                    for item in original.blobs{try db.storeImmutable(blob(item,source:source))}
                }else{try equal(db,format:format,source:source,original:original)}
            };try db.close()
        }catch{try? db.close();throw error}
        let reopened=try LocalSQLiteConnection(atTrustedURL:url,creationPolicy:.openExisting,protection:.complete)
        do{try reopened.withReadTransaction{try equal(reopened,format:format,source:source,original:original);try reopened.synchronizeRecoveryHead(expected:original.current)};try reopened.close()}
        catch{try? reopened.close();throw error}
    }
    private static func blob(_ item:LocalLegacyCopyVerifier.Item,source:LocalCopiedDirectory044)throws->SQLiteBlob {
        guard let bytes=try source.read(item.name,maximum:LocalSQLiteGameStore.blobLimit),bytes.count==item.bytes,GameDataBundle.hash(bytes)==item.hash else{throw LocalStoreFailure.corrupt}
        return SQLiteBlob(key:String(item.name.dropLast(5)),hash:item.hash,canonical:bytes)
    }
    private static func equal(_ db:LocalSQLiteConnection,format:LocalCopiedStoreFormat,source:LocalCopiedDirectory044,original:LocalLegacyCopyVerifier.Snapshot)throws {
        guard try db.metadata()==SQLiteMetadata(accountKey:format.accountKey,genesisID:format.genesisID,importRevision:format.sourceRevision,importHash:format.sourceHeadHash,migrationComplete:true),try db.head(.current)==original.current,try db.head(.predecessor)==original.predecessor else{throw LocalStoreFailure.corrupt}
        var cursor:String?,index=0
        while true {
            let page=try db.inventory(afterKey:cursor);if page.isEmpty{break}
            for row in page {
                guard index<original.blobs.count else{throw LocalStoreFailure.corrupt};let item=original.blobs[index],key=String(item.name.dropLast(5))
                guard row.key==key,row.hash==item.hash,row.byteCount==Int64(item.bytes),try db.career(key)==blob(item,source:source)else{throw LocalStoreFailure.corrupt};index+=1
            };cursor=page.last!.key
        };guard index==original.blobs.count else{throw LocalStoreFailure.corrupt}
    }
}
