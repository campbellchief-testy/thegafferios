import Foundation

struct SQLiteAccountHead {
    var accountKey: String, genesisID: String
    var revision: Int64
    var previousRevision: Int64?, previousHash: String?
    var balance: Int64
    var ledger: [LocalJSONValue]
    var careers: [String:LocalCareerReference]
    var current: String?
    var pending: LocalPendingCommand?
    var schemaVersion:Int64 = 1
    var manualSlots:[LocalNamedManualSlot] = []
    var retiredCareers:[String:LocalCareerDeletion.Receipt] = [:]
    var pendingCleanup:String?
    var json: LocalJSONValue {
        var d:[String:LocalJSONValue] = ["schema_version":.integer(schemaVersion),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"revision":.integer(revision),"previous_revision":previousRevision.map(LocalJSONValue.integer) ?? .null,"previous_hash":previousHash.map(LocalJSONValue.string) ?? .null,"balance":.integer(balance),"ledger":.array(ledger),"careers":.object(careers.mapValues(\.json)),"current":current.map(LocalJSONValue.string) ?? .null,"pending":pending?.json ?? .null]
        // Absence is deliberate: all schema1 encodings retain their original bytes.
        if schemaVersion >= 2 {d["manual_slots"] = .array(manualSlots.map(\.json))}
        if schemaVersion == 3 {d["retired_careers"] = .object(retiredCareers.mapValues(\.json));d["pending_cleanup"] = pendingCleanup.map(LocalJSONValue.string) ?? .null}
        return .object(d)
    }
    var snapshot: LocalAccountSnapshot { LocalAccountSnapshot(revision:revision,balance:balance,careers:careers.keys.sorted().map{careers[$0]!},currentCareerID:current,pending:pending,ledger:ledger) }
    static func genesis(_ claim: LocalAccountClaim) -> SQLiteAccountHead {
        let grant = LocalJSONValue.object(["id":.string("grant-"+claim.genesisID),"revision":.integer(1),"kind":.string("initial_grant"),"career_id":.null,"delta":.integer(500),"balance":.integer(500)])
        return SQLiteAccountHead(accountKey:claim.accountKey,genesisID:claim.genesisID,revision:1,balance:500,ledger:[grant],careers:[:])
    }
    init(accountKey: String, genesisID: String, revision: Int64, balance: Int64, ledger: [LocalJSONValue], careers: [String:LocalCareerReference]) { self.accountKey = accountKey; self.genesisID = genesisID; self.revision = revision; self.balance = balance; self.ledger = ledger; self.careers = careers }
    init(json: LocalJSONValue) throws {
        let keys:Set<String>=["schema_version","account_key","genesis_id","revision","previous_revision","previous_hash","balance","ledger","careers","current","pending"]
        guard let version=json["schema_version"]?.integer,(1...3).contains(version) else{throw LocalStoreFailure.corrupt}
        let d=try LocalStoreCodec.object(json,keys:version == 3 ? keys.union(["manual_slots","retired_careers","pending_cleanup"]):version == 2 ? keys.union(["manual_slots"]):keys)
        schemaVersion=version
        if version >= 2 {
            guard let slots=d["manual_slots"]?.array,(version == 3 || !slots.isEmpty),slots.count<=5 else{throw LocalStoreFailure.corrupt}
            let decoded=try slots.map{try LocalNamedManualSlot(json:$0)}
            for i in decoded.indices {let name=decoded[i].name;guard !decoded[..<i].contains(where:{LocalNamedManualSaves.sameName($0.name,name)})else{throw LocalStoreFailure.corrupt}}
            manualSlots=decoded
        }
        if version == 3 {
            guard let rows=d["retired_careers"]?.object,!rows.isEmpty,d["pending_cleanup"] == .null || d["pending_cleanup"]?.string.map(LocalStoreCodec.isID) == true else{throw LocalStoreFailure.corrupt}
            retiredCareers=try rows.mapValues{try LocalCareerDeletion.Receipt(json:$0)};pendingCleanup=d["pending_cleanup"]?.string
            for(id,receipt)in retiredCareers{guard id == receipt.careerID else{throw LocalStoreFailure.corrupt}}
            let outstanding=retiredCareers.values.filter(\.cleanupPending)
            guard outstanding.count<=1,(outstanding.first?.careerID) == pendingCleanup else{throw LocalStoreFailure.corrupt}
        }
        accountKey = try LocalStoreCodec.string(d,"account_key"); genesisID = try LocalStoreCodec.string(d,"genesis_id"); revision = try LocalStoreCodec.integer(d,"revision",minimum:1); balance = try LocalStoreCodec.integer(d,"balance")
        guard LocalStoreCodec.isHash(accountKey), LocalStoreCodec.isID(genesisID), let rows = d["ledger"]?.array, let refs = d["careers"]?.object, d["current"] == .null || d["current"]?.string != nil else { throw LocalStoreFailure.corrupt }
        ledger = rows; careers = try refs.mapValues{try LocalCareerReference(json:$0)}; current = d["current"]?.string; pending = d["pending"] == .null ? nil : try LocalPendingCommand(json:d["pending"]!)
        previousRevision = d["previous_revision"] == .null ? nil : try LocalStoreCodec.integer(d,"previous_revision",minimum:1); previousHash = d["previous_hash"]?.string
        guard (revision == 1 && d["previous_revision"] == .null && d["previous_hash"] == .null) || (revision > 1 && previousRevision == revision-1 && previousHash.map(LocalStoreCodec.isHash) == true), rows.count >= 1, rows.count <= 501, current == nil || careers[current!] != nil else { throw LocalStoreFailure.corrupt }
        let retired=retiredCareers.values.sorted{$0.removedRevision<$1.removedRevision}
        for(i,receipt)in retired.enumerated(){
            guard careers[receipt.careerID] == nil,receipt.removedRevision<=revision,receipt.cleanupPending ? (revision == receipt.removedRevision && pending == nil):(receipt.cleanupRevision<=revision) else{throw LocalStoreFailure.corrupt}
            if i>0{guard retired[i-1].cleanupRevision<receipt.removedRevision else{throw LocalStoreFailure.corrupt}}
        }
        for (id,ref) in careers { guard retiredCareers[id] == nil,id == ref.careerID, ref.revision < revision else { throw LocalStoreFailure.corrupt } }
        for slot in manualSlots {
            guard let current=careers[slot.reference.careerID],slot.reference.revision<=current.revision,slot.reference.revision<revision else{throw LocalStoreFailure.corrupt}
            if slot.reference.revision == current.revision {guard slot.reference == current else{throw LocalStoreFailure.corrupt}}
        }
        if let p = pending { guard pendingCleanup == nil,retiredCareers[p.careerID] == nil,p.accountKey == accountKey, p.reservedRevision == revision, p.action == .createCareer ? careers[p.careerID] == nil : (current == p.careerID && careers[p.careerID] == p.source) else { throw LocalStoreFailure.corrupt } }
        var running: Int64 = 0, last: Int64 = 0
        for (i,row) in rows.enumerated() {
            let e = try LocalStoreCodec.object(row,keys:["id","revision","kind","career_id","delta","balance"]), r = try LocalStoreCodec.integer(e,"revision",minimum:1)
            guard r > last, r <= revision else { throw LocalStoreFailure.corrupt }; last = r
            if i == 0 { guard e["id"] == .string("grant-"+genesisID), r == 1, e["kind"] == .string("initial_grant"), e["career_id"] == .null, e["delta"] == .integer(500) else { throw LocalStoreFailure.corrupt }; running = 500 }
            else { guard e["id"] == .string("load-\(r)"), e["kind"] == .string("load"), e["delta"] == .integer(-1), let id = e["career_id"]?.string,(careers[id] != nil || retiredCareers[id].map{r<$0.removedRevision} == true), running > 0 else { throw LocalStoreFailure.corrupt }; running -= 1 }
            guard e["balance"] == .integer(running) else { throw LocalStoreFailure.corrupt }
        }
        guard balance == running else { throw LocalStoreFailure.corrupt }
    }
}


/// Deliberate bounded duplication of current Store head semantics; LocalStoreCodec keeps identical envelope bytes/caps.
enum LocalSQLiteHeadCodec {
    static func decode(_ row:SQLiteHead) throws -> SQLiteAccountHead {
        guard row.hash==GameDataBundle.hash(row.canonical) else{throw LocalStoreFailure.corrupt}
        let head=try SQLiteAccountHead(json:LocalStoreCodec.unwrap(row.canonical,maximumBytes:LocalSQLiteSchema.headLimit))
        guard head.revision==row.revision else{throw LocalStoreFailure.corrupt};return head
    }
    static func row(_ head:SQLiteAccountHead,role:SQLiteHeadRole = .current) throws -> SQLiteHead {
        _ = try SQLiteAccountHead(json:head.json)
        let bytes=try LocalStoreCodec.wrap(head.json,maximumBytes:LocalSQLiteSchema.headLimit)
        return SQLiteHead(role:role,revision:head.revision,hash:GameDataBundle.hash(bytes),canonical:bytes)
    }
}
