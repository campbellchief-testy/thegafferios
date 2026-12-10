import Foundation

/// Data-only legacy decoding. Never constructs LocalGameFiles/LocalGameStore or repairs a source.
internal enum LocalLegacyCopyVerifier {
    struct Item:Equatable {let name:String,hash:String;let bytes:Int}
    struct Snapshot:Equatable {
        let current:SQLiteHead,predecessor:SQLiteHead?,items:[Item],blobs:[Item]
        let totalBytes:Int64
    }
    static func head(_ data:Data,role:SQLiteHeadRole)throws->(SQLiteHead,SQLiteAccountHead) {
        let value=try LocalStoreCodec.unwrap(data,maximumBytes:LocalSQLiteGameStore.headLimit)
        guard value["schema_version"] == .integer(1)else{throw LocalStoreFailure.corrupt}
        let h=try SQLiteAccountHead(json:value)
        return (SQLiteHead(role:role,revision:h.revision,hash:GameDataBundle.hash(data),canonical:data),h)
    }
    static func candidate(_ data:Data,key:String,format:LocalCopiedStoreFormat)throws->(LocalCareerRecord,[String:LocalJSONValue]) {
        let d=try LocalStoreCodec.object(LocalStoreCodec.unwrap(data,maximumBytes:LocalSQLiteGameStore.blobLimit),keys:["schema_version","account_key","genesis_id","command_digest","source_hash","reserved_revision","record"])
        guard d["schema_version"] == .integer(1),d["account_key"] == .string(format.accountKey),d["genesis_id"] == .string(format.genesisID),LocalStoreCodec.isHash(try LocalStoreCodec.string(d,"command_digest")),d["source_hash"] == .null || d["source_hash"]?.string.map(LocalStoreCodec.isHash) == true else{throw LocalStoreFailure.corrupt}
        let record=try LocalCareerRecord(json:d["record"]!),revision=try LocalStoreCodec.integer(d,"reserved_revision",minimum:2)
        guard revision<LocalStoreCodec.maximumRevision,key == "career-\(record.careerID)-\(revision)"else{throw LocalStoreFailure.corrupt}
        _=try LocalCareerReference(record:record,revision:revision,blobHash:GameDataBundle.hash(data))
        return(record,d)
    }
    static func temporary(_ name:String)->Bool {
        for prefix in [".local-",".protection-",".import044-"] where name.hasPrefix(prefix) && name.hasSuffix(".tmp") {
            let id=String(name.dropFirst(prefix.count).dropLast(4));if LocalStoreCodec.isID(id) || (prefix==".protection-" && UUID(uuidString:id)?.uuidString==id){return true}
        };return false
    }
    /// Called with the original existing source lock held for the entire import/publication.
    static func inspect(_ directory:LocalCopiedDirectory044,format:LocalCopiedStoreFormat)throws->Snapshot {
        guard let currentBytes=try directory.read("account.json",maximum:LocalSQLiteGameStore.headLimit)else{throw LocalStoreFailure.corrupt}
        let (current,h)=try head(currentBytes,role:.current)
        guard h.accountKey==format.accountKey,h.genesisID==format.genesisID,h.revision==format.sourceRevision,current.hash==format.sourceHeadHash,h.pending==nil else{throw LocalStoreFailure.claimUnavailable}
        let previousBytes=try directory.read("predecessor.json",maximum:LocalSQLiteGameStore.headLimit)
        let previous=try previousBytes.map{try head($0,role:.predecessor)}
        if h.revision==1 {
            guard previous==nil,h.balance==500,h.careers.isEmpty,h.current==nil,h.ledger.count==1 else{throw LocalStoreFailure.corrupt}
        }else{
            guard let (row,p)=previous,p.accountKey==h.accountKey,p.genesisID==h.genesisID,p.revision==h.revision-1,h.previousHash==row.hash else{throw LocalStoreFailure.corrupt}
            try transition(p,to:h,directory:directory,format:format)
        }
        var inventory:[Item]=[],blobs:[Item]=[],total:Int64=0
        for name in try directory.names() {
            if name=="store-format.json" {continue}
            let isBlob=name.hasPrefix("career-") && name.hasSuffix(".json")
            let maximum:Int
            if isBlob{maximum=LocalSQLiteGameStore.blobLimit}
            else if name=="account.json" || name=="predecessor.json"{maximum=LocalSQLiteGameStore.headLimit}
            else if name=="account.lock"{maximum=4096}
            else if temporary(name){maximum=LocalSQLiteGameStore.blobLimit}
            else{throw LocalStoreFailure.corrupt}
            guard let data=try directory.read(name,maximum:maximum,allowEmpty:name=="account.lock" || temporary(name))else{throw LocalStoreFailure.corrupt}
            let addition=total.addingReportingOverflow(Int64(data.count));guard !addition.overflow else{throw LocalStoreFailure.unsupportedSize};total=addition.partialValue
            let item=Item(name:name,hash:GameDataBundle.hash(data),bytes:data.count);inventory.append(item)
            if isBlob{_=try candidate(data,key:String(name.dropLast(5)),format:format);blobs.append(item)}
        }
        for source in [h,previous?.1].compactMap({$0}) {
            for ref in source.careers.values {
                guard let data=try directory.read(ref.blobKey+".json",maximum:LocalSQLiteGameStore.blobLimit),GameDataBundle.hash(data)==ref.blobHash else{throw LocalStoreFailure.corrupt}
                let(record,_)=try candidate(data,key:ref.blobKey,format:format)
                guard try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash)==ref else{throw LocalStoreFailure.corrupt}
            }
        }
        return Snapshot(current:current,predecessor:previous?.0,items:inventory,blobs:blobs,totalBytes:total)
    }
    private static func transition(_ old:SQLiteAccountHead,to next:SQLiteAccountHead,directory:LocalCopiedDirectory044,format:LocalCopiedStoreFormat)throws {
        if let p=old.pending {
            guard next.balance==old.balance,next.ledger==old.ledger,next.current==p.careerID,let ref=next.careers[p.careerID],ref.revision==p.reservedRevision else{throw LocalStoreFailure.corrupt}
            var a=old.careers,b=next.careers;a.removeValue(forKey:p.careerID);b.removeValue(forKey:p.careerID)
            guard a==b,let data=try directory.read(ref.blobKey+".json",maximum:LocalSQLiteGameStore.blobLimit),GameDataBundle.hash(data)==ref.blobHash else{throw LocalStoreFailure.corrupt}
            let(record,d)=try candidate(data,key:ref.blobKey,format:format)
            guard d["command_digest"] == .string(try p.digest),d["source_hash"] == (p.source.map{.string($0.blobHash)} ?? .null),try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash)==ref else{throw LocalStoreFailure.corrupt}
        }else{
            guard old.balance>0,next.balance==old.balance-1,next.careers==old.careers,let id=next.current,old.careers[id] != nil,next.ledger.count==old.ledger.count+1,Array(next.ledger.dropLast())==old.ledger else{throw LocalStoreFailure.corrupt}
            guard next.ledger.last == .object(["id":.string("load-\(next.revision)"),"revision":.integer(next.revision),"kind":.string("load"),"career_id":.string(id),"delta":.integer(-1),"balance":.integer(next.balance)])else{throw LocalStoreFailure.corrupt}
        }
    }
}
