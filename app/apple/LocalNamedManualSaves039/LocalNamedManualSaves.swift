import Foundation

/// Exact native names; no SQL-collation/import compatibility or historical restore API.
internal enum LocalNamedManualSaves {
    static func sameName(_ a:String,_ b:String)->Bool {a.utf8.elementsEqual(b.utf8)}
    static func validateName(_ name:String)throws {
        guard !name.isEmpty,name.unicodeScalars.count<=40,name.utf8.count<=160 else{throw LocalBackendFailure.invalidRequest}
    }
    private static func formatter()->DateFormatter {
        let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.calendar=Calendar(identifier:.gregorian);f.timeZone=TimeZone(secondsFromGMT:0);f.dateFormat="yyyy-MM-dd'T'HH:mm:ss.SSS'Z'";f.isLenient=false;return f
    }
    static func validateTimestamp(_ value:String)throws {
        guard value.utf8.count==24,value.utf8.allSatisfy({$0<128}),value.prefix(4) != "0000",let date=formatter().date(from:value),formatter().string(from:date)==value else{throw LocalBackendFailure.invalidRequest}
    }
    static func timestamp(_ date:Date)throws->String {let value=formatter().string(from:date);try validateTimestamp(value);return value}
    static func detail(name:String,savedAt:String)throws->LocalJSONValue {
        try validateName(name);try validateTimestamp(savedAt)
        return .object(["slot_name":.string(name),"saved_at":.string(savedAt)])
    }
    /// Ordered array lookup is byte-exact even for canonically equivalent Unicode spellings.
    static func replacing(_ slots:[LocalNamedManualSlot],name:String,savedAt:String,reference:LocalCareerReference)throws->[LocalNamedManualSlot] {
        try validateName(name);try validateTimestamp(savedAt)
        var result=slots
        if let i=result.firstIndex(where:{sameName($0.name,name)}) {
            result[i]=LocalNamedManualSlot(name:name,reference:reference,createdAt:result[i].createdAt,savedAt:savedAt)
        }else{
            guard result.count<5 else{throw LocalBackendFailure.conflict}
            result.append(LocalNamedManualSlot(name:name,reference:reference,createdAt:savedAt,savedAt:savedAt))
        }
        return result
    }
}

/// Value projection only. A constructed reference/entry is never an ownership proof.
internal struct LocalNamedManualSlot:Equatable {
    let name:String
    let reference:LocalCareerReference
    let createdAt:String
    let savedAt:String
    static func ==(a:Self,b:Self)->Bool {LocalNamedManualSaves.sameName(a.name,b.name) && a.reference==b.reference && a.createdAt==b.createdAt && a.savedAt==b.savedAt}
    var json:LocalJSONValue {.object(["name":.string(name),"reference":reference.json,"created_at":.string(createdAt),"saved_at":.string(savedAt)])}
    init(name:String,reference:LocalCareerReference,createdAt:String,savedAt:String){self.name=name;self.reference=reference;self.createdAt=createdAt;self.savedAt=savedAt}
    init(json:LocalJSONValue)throws {
        let d=try LocalStoreCodec.object(json,keys:["name","reference","created_at","saved_at"])
        name=try LocalStoreCodec.string(d,"name");createdAt=try LocalStoreCodec.string(d,"created_at");savedAt=try LocalStoreCodec.string(d,"saved_at");reference=try LocalCareerReference(json:d["reference"]!)
        do{try LocalNamedManualSaves.validateName(name);try LocalNamedManualSaves.validateTimestamp(createdAt);try LocalNamedManualSaves.validateTimestamp(savedAt)}catch{throw LocalStoreFailure.corrupt}
    }
}
internal struct LocalNamedManualSaveMetadata {let name:String;let savedAt:String}
