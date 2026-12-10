import Foundation
import Darwin

/// The only claim provider admitted by the copied origin. No Keychain object/callback is accepted.
internal final class LocalCopiedClaimData044:LocalAccountClaimStore {
    private let lock=NSLock()
    private var claim:LocalAccountClaim,data:Data
    fileprivate init(_ data:Data)throws {let c=try LocalAccountClaim(data:data);guard c.phase == .ready else{throw LocalStoreFailure.claimUnavailable};claim=c;self.data=data}
    func load(accountKey:String)throws->LocalAccountClaim? {lock.lock();defer{lock.unlock()};guard accountKey==claim.accountKey else{throw LocalStoreFailure.claimUnavailable};return claim}
    func addInitializing(_ claim:LocalAccountClaim)throws {throw LocalStoreFailure.claimUnavailable}
    func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {
        lock.lock();defer{lock.unlock()}
        guard claim==expected,next.accountKey==claim.accountKey,next.genesisID==claim.genesisID,next.phase == .ready,next.revision>claim.revision else{throw LocalStoreFailure.claimUnavailable}
        let bytes=try next.json.encoded(maximumBytes:4096);claim=next;data=bytes
    }
    func exportedData()->Data {lock.lock();defer{lock.unlock()};return data}
}

/// No caller can manufacture import authority from paths or booleans.
internal struct LocalCopiedSQLiteImportReceipt {
    let root:URL
    let format:LocalCopiedStoreFormat
    let pointer:Data
    let claims:LocalCopiedClaimData044
    private init(root:URL,format:LocalCopiedStoreFormat,pointer:Data,claims:LocalCopiedClaimData044){self.root=root;self.format=format;self.pointer=pointer;self.claims=claims}
    fileprivate static func verified(root:URL,format:LocalCopiedStoreFormat,pointer:Data,claims:LocalCopiedClaimData044)->Self {Self(root:root,format:format,pointer:pointer,claims:claims)}
    func makeStore()throws->LocalSQLiteGameStore {try LocalSQLiteGameStore(copiedImport:self)}
    func exportedClaimData()->Data {claims.exportedData()}
    /// Invoked under target lock BEFORE opening SQLite. No inverse source-lock acquisition.
    func validatePointer()throws {
        _=try LocalCopiedDirectory044.copyRoot(root)
        let source=try LocalCopiedDirectory044(format.sourceNamespace(root:root))
        guard try source.read("store-format.json",maximum:4096)==pointer,try LocalCopiedStoreFormat(data:pointer)==format else{throw LocalStoreFailure.corrupt}
    }
}

internal enum LocalCopiedSQLiteImporter {
    /// Original import/retry: an advanced target is deliberately NOT an original-import completion.
    static func importCopy(root:URL,readyClaimData:Data)throws->LocalCopiedSQLiteImportReceipt {
        let root=try LocalCopiedDirectory044.copyRoot(root),claims=try LocalCopiedClaimData044(readyClaimData)
        let claim=try LocalAccountClaim(data:readyClaimData)
        let format=try LocalCopiedStoreFormat(claim:claim),pointer=try format.bytes
        let parent=try LocalCopiedDirectory044(root),source=try LocalCopiedDirectory044(format.sourceNamespace(root:root))
        return try source.withAccountLock(create:false) {
            let original=try LocalLegacyCopyVerifier.inspect(source,format:format)
            let switched=try source.read("store-format.json",maximum:4096)
            if let old=switched{guard old==pointer else{throw LocalStoreFailure.corrupt}}
            let target=try switched == nil ? parent.makeChild("gaffer-sqlite-"+format.accountKey):LocalCopiedDirectory044(format.targetNamespace(root:root))
            return try target.withAccountLock(create:switched == nil) {
                try targetNames(target)
                let url=target.url.appendingPathComponent("game.sqlite")
                var info=stat();let status=lstat(url.path,&info)
                guard status==0 || (switched==nil && errno==ENOENT) else{throw LocalStoreFailure.inaccessible}
                let db=try LocalSQLiteConnection(atTrustedURL:url,creationPolicy:status==0 ? .openExisting:.createNew,protection:.temporaryTestPOSIX)
                do{
                    try db.withImmediateTransaction {
                        if try db.isLogicallyEmptyAndForeignKeysValid() {
                            guard switched==nil else{throw LocalStoreFailure.corrupt}
                            try db.insertMetadata(accountKey:format.accountKey,genesisID:format.genesisID,importRevision:format.sourceRevision,importHash:format.sourceHeadHash,migrationComplete:true)
                            try db.insertHead(original.current)
                            if let predecessor=original.predecessor{try db.insertHead(predecessor)}
                            for item in original.blobs {try db.storeImmutable(readBlob(item,source:source))}
                        }else{try verify(db,source:source,snapshot:original,format:format)}
                    }
                    try db.close()
                }catch{try? db.close();throw error}
                // RW reopen/stable read + the existing real VFS FULL-sync/directory barrier.
                let reopened=try LocalSQLiteConnection(atTrustedURL:url,creationPolicy:.openExisting,protection:.temporaryTestPOSIX)
                do{try reopened.withReadTransaction {try verify(reopened,source:source,snapshot:original,format:format);try reopened.synchronizeRecoveryHead(expected:original.current)};try reopened.close()}
                catch{try? reopened.close();throw error}
                guard try LocalLegacyCopyVerifier.inspect(source,format:format)==original,claims.exportedData()==readyClaimData else{throw LocalStoreFailure.corrupt}
                try source.publishFormat(pointer)
                return .verified(root:root,format:format,pointer:pointer,claims:claims)
            }
        }
    }
    /// Later copied-target reopen: immutable import anchor stays fixed; current target may legitimately advance.
    static func reopenCopy(root:URL,latestReadyClaimData:Data)throws->LocalCopiedSQLiteImportReceipt {
        let root=try LocalCopiedDirectory044.copyRoot(root),claims=try LocalCopiedClaimData044(latestReadyClaimData),claim=try LocalAccountClaim(data:latestReadyClaimData)
        let source=try LocalCopiedDirectory044(root.appendingPathComponent(claim.accountKey,isDirectory:true))
        return try source.withAccountLock(create:false) {
            guard let pointer=try source.read("store-format.json",maximum:4096)else{throw LocalStoreFailure.corrupt}
            let format=try LocalCopiedStoreFormat(data:pointer)
            guard format.accountKey==claim.accountKey,format.genesisID==claim.genesisID,claim.revision>=format.sourceRevision else{throw LocalStoreFailure.claimUnavailable}
            _=try LocalLegacyCopyVerifier.inspect(source,format:format)
            let receipt=LocalCopiedSQLiteImportReceipt.verified(root:root,format:format,pointer:pointer,claims:claims)
            // No target flock held here: the actual S2 entry acquires it exactly once.
            _=try receipt.makeStore().library()
            return receipt
        }
    }
    private static func targetNames(_ target:LocalCopiedDirectory044)throws {
        guard try target.names().allSatisfy({["account.lock","game.sqlite","game.sqlite-journal"].contains($0)})else{throw LocalStoreFailure.corrupt}
    }
    private static func readBlob(_ item:LocalLegacyCopyVerifier.Item,source:LocalCopiedDirectory044)throws->SQLiteBlob {
        guard let bytes=try source.read(item.name,maximum:LocalSQLiteGameStore.blobLimit),bytes.count==item.bytes,GameDataBundle.hash(bytes)==item.hash else{throw LocalStoreFailure.corrupt}
        return SQLiteBlob(key:String(item.name.dropLast(5)),hash:item.hash,canonical:bytes)
    }
    private static func verify(_ db:LocalSQLiteConnection,source:LocalCopiedDirectory044,snapshot:LocalLegacyCopyVerifier.Snapshot,format:LocalCopiedStoreFormat)throws {
        guard try db.metadata()==SQLiteMetadata(accountKey:format.accountKey,genesisID:format.genesisID,importRevision:format.sourceRevision,importHash:format.sourceHeadHash,migrationComplete:true),try db.head(.current)==snapshot.current,try db.head(.predecessor)==snapshot.predecessor else{throw LocalStoreFailure.corrupt}
        var cursor:String?,offset=0
        while true {
            let page=try db.inventory(afterKey:cursor)
            if page.isEmpty{break}
            for row in page {
                guard offset<snapshot.blobs.count else{throw LocalStoreFailure.corrupt}
                let item=snapshot.blobs[offset],key=String(item.name.dropLast(5))
                guard row.key==key,row.hash==item.hash,row.byteCount==Int64(item.bytes),try db.career(key)==readBlob(item,source:source)else{throw LocalStoreFailure.corrupt}
                offset+=1
            };cursor=page.last!.key
        }
        guard offset==snapshot.blobs.count else{throw LocalStoreFailure.corrupt}
    }
}
