import Foundation

internal enum LocalBackendFrontendFailure:Error {case invalidRequest,contextInvalid,unsupportedProgression,projectionUnavailable}
/// Closed first-slice protocol. Version/binding/epochs fence a native document, never select an account.
internal struct LocalBackendFrontendRequest {
    let action:String,origin:LocalOrigin?,revision:Int64?,careerID:String?
    let fields:[String:LocalJSONValue]
    let validatedData:Data,nativeBinding:String
    static let actions:[String:Set<String>] = [
        "localLibrary":[],"resumeLocalCareer":[],
        "createLocalCareer":["expectedAccountRevision","careerName","clubOptionID","countryOptionID"],
        "saveLocalCareer":["expectedAccountRevision","careerID"],
        "loadLocalCareer":["expectedAccountRevision","ownedCareerID"],
        "finishLocalPendingAction":["expectedAccountRevision"]]
    private static let echoes:Set<String>=["expectedNativeAccountEpoch","expectedViewEpoch"]
    /// Bound traversal precedes Foundation serialization on MainActor.
    init(body:Any,binding:String)throws {
        var nodes=0,bytes=0
        func string(_ s:String)throws {let size=s.utf8.prefix(32769).count;guard size<=32768 else{throw LocalBackendFrontendFailure.invalidRequest};bytes+=size+2}
        func visit(_ value:Any,_ depth:Int)throws {
            nodes+=1;bytes+=2;guard depth<=12,nodes<=512,bytes<=32768 else{throw LocalBackendFrontendFailure.invalidRequest}
            if let d=value as? NSDictionary {guard d.count<=32 else{throw LocalBackendFrontendFailure.invalidRequest};for(k,v)in d{guard let k=k as? String else{throw LocalBackendFrontendFailure.invalidRequest};try string(k);try visit(v,depth+1)}}
            else if let a=value as? NSArray {guard a.count<=32 else{throw LocalBackendFrontendFailure.invalidRequest};for v in a{try visit(v,depth+1)}}
            else if let s=value as? String {try string(s)}
            else if value is NSNumber || value is NSNull {} else{throw LocalBackendFrontendFailure.invalidRequest}
            guard bytes<=32768 else{throw LocalBackendFrontendFailure.invalidRequest}
        }
        try visit(body,0)
        guard JSONSerialization.isValidJSONObject(body),let data=try? JSONSerialization.data(withJSONObject:body),data.count<=32768 else{throw LocalBackendFrontendFailure.invalidRequest}
        try self.init(data:data,binding:binding)
    }
    init(data:Data,binding:String)throws {
        guard let d=try LocalJSONValue.decode(data,maximumBytes:32768).object,d["version"] == .integer(1),d["binding"] == .string(binding),let action=d["action"]?.string,let required=Self.actions[action] else{throw LocalBackendFrontendFailure.invalidRequest}
        let present=Set(d.keys).intersection(Self.echoes)
        if present.isEmpty {guard action == "localLibrary" else{throw LocalBackendFrontendFailure.contextInvalid};origin=nil}
        else {
            guard present == Self.echoes else{throw LocalBackendFrontendFailure.invalidRequest}
            origin=LocalOrigin(nativeAccountEpoch:try Self.text(d["expectedNativeAccountEpoch"],limit:128),viewEpoch:try Self.text(d["expectedViewEpoch"],limit:128))
        }
        var keys=required.union(["action","version","binding"]).union(present)
        if action == "createLocalCareer",d["customClubName"] != nil{keys.insert("customClubName")}
        guard Set(d.keys)==keys else{throw LocalBackendFrontendFailure.invalidRequest}
        revision=required.contains("expectedAccountRevision") ? try Self.integer(d["expectedAccountRevision"]):nil
        let id=d["careerID"] ?? d["ownedCareerID"]
        if let id {guard let s=id.string,LocalStoreCodec.isID(s)else{throw LocalBackendFrontendFailure.invalidRequest};careerID=s}else{careerID=nil}
        if action == "createLocalCareer" {
            _=try Self.text(d["careerName"],limit:128)
            for key in ["clubOptionID","countryOptionID"] {_=try Self.option(d[key])}
            if let custom=d["customClubName"]{_=try Self.text(custom,limit:128)}
        }
        self.action=action;fields=d;validatedData=data;nativeBinding=binding
    }
    static func integer(_ value:LocalJSONValue?)throws->Int64 {guard let n=value?.integer,n>=1,n<=LocalStoreCodec.maximumRevision else{throw LocalBackendFrontendFailure.invalidRequest};return n}
    static func text(_ value:LocalJSONValue?,limit:Int)throws->String {guard let s=value?.string,!s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,s.utf8.count<=limit else{throw LocalBackendFrontendFailure.invalidRequest};return s}
    static func option(_ value:LocalJSONValue?)throws->String {let s=try text(value,limit:128);guard s.range(of:"^[A-Za-z0-9._:-]+$",options:.regularExpression) != nil else{throw LocalBackendFrontendFailure.invalidRequest};return s}
}
