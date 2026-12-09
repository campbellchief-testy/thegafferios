import Foundation

/// Exact public R4 commands. Native transport binding/epochs are fences, never identity selectors.
struct LocalBridgeRequest {
    let action:String, origin:LocalOrigin?, revision:Int64?, careerID:String?
    let fields:[String:LocalJSONValue]
    private static let common:Set<String> = ["expectedNativeAccountEpoch","expectedViewEpoch"]
    static let keys:[String:Set<String>] = [
        "localLibrary":[],"resumeLocalCareer":[],"nativeSignIn":[],"nativeSignOut":[],
        "createLocalCareer":["expectedAccountRevision","careerName","clubOptionID","countryOptionID"],
        "loadLocalCareer":["expectedAccountRevision","ownedCareerID"],
        "localTeamAdvice":["careerID","expectedAccountRevision","formation"],
        "playLocalFirstFriendly":["careerID","expectedAccountRevision","selection","playbackMode"],
        "playLocalNextFriendly":["careerID","expectedAccountRevision","fixtureIndex","selection","playbackMode"],
        "processLocalWeekly":["careerID","expectedAccountRevision"],"acknowledgeLocalWeekly":["careerID","expectedAccountRevision"],
        "renewLocalExpiredPlayer":["careerID","expectedAccountRevision","selectionKey","weeklyWageMinorUnits","years","signingFeeMinorUnits"],
        "releaseLocalExpiredPlayer":["careerID","expectedAccountRevision","selectionKey"],
        "signLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],"retainLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],"releaseLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],
        "keepLocalOffersOpen":["careerID","expectedAccountRevision"],"saveLocalCareer":["careerID","expectedAccountRevision"],"finishLocalPendingAction":["expectedAccountRevision"]]
    /// Bound WebKit's already-materialized graph before serialization on the UI actor.
    private static func bound(_ body:Any)throws {
        var nodes = 0,bytes = 0
        func text(_ s:String)throws {let n = s.utf8.prefix(32769).count;guard n <= 32768 else {throw LocalHostFailure.invalidRequest};bytes += n+2;guard bytes <= 32768 else {throw LocalHostFailure.invalidRequest}}
        func visit(_ value:Any,_ depth:Int)throws {
            nodes += 1;bytes += 2
            guard nodes <= 2048,bytes <= 32768,depth <= 16 else {throw LocalHostFailure.invalidRequest}
            if value is NSNull || value is NSNumber {return}
            if let s = value as? String {try text(s);return}
            if let d = value as? NSDictionary {
                guard d.count <= 128 else {throw LocalHostFailure.invalidRequest}
                for (key,value) in d {guard let k = key as? String else {throw LocalHostFailure.invalidRequest};try text(k);try visit(value,depth+1)};return
            }
            if let a = value as? NSArray {guard a.count <= 128 else {throw LocalHostFailure.invalidRequest};for value in a {try visit(value,depth+1)};return}
            throw LocalHostFailure.invalidRequest
        }
        try visit(body,0)
    }
    init(body:Any,binding:String) throws {
        try Self.bound(body)
        guard JSONSerialization.isValidJSONObject(body),let data = try? JSONSerialization.data(withJSONObject:body),data.count <= 32768 else { throw LocalHostFailure.invalidRequest }
        try self.init(data:data,binding:binding)
    }
    init(data:Data,binding:String) throws {
        guard let d = try LocalJSONValue.decode(data,maximumBytes:32768).object,
              d["version"] == .integer(1),d["binding"] == .string(binding),let action = d["action"]?.string,let required = Self.keys[action] else { throw LocalHostFailure.invalidRequest }
        let echoes = Set(d.keys).intersection(Self.common)
        guard echoes.isEmpty || echoes == Self.common else { throw LocalHostFailure.invalidRequest }
        if echoes.isEmpty {
            guard action == "localLibrary" || action == "nativeSignIn" else { throw LocalHostFailure.invalidRequest }
            origin = nil
        } else {
            guard action != "nativeSignIn" else { throw LocalHostFailure.invalidRequest }
            func epoch(_ key:String)throws->String { guard let s = d[key]?.string,!s.isEmpty,s.utf8.count <= 128 else {throw LocalHostFailure.invalidRequest};return s }
            origin = try LocalOrigin(nativeAccountEpoch:epoch("expectedNativeAccountEpoch"),viewEpoch:epoch("expectedViewEpoch"))
        }
        var allowed = required.union(["action","version","binding"]).union(echoes)
        if action == "createLocalCareer",d["customClubName"] != nil { allowed.insert("customClubName") }
        guard Set(d.keys) == allowed else { throw LocalHostFailure.invalidRequest }
        self.action = action;fields = d
        if required.contains("expectedAccountRevision") { revision = try Self.integer(d["expectedAccountRevision"],minimum:1) } else { revision = nil }
        if let v = d["careerID"] ?? d["ownedCareerID"] {
            guard let s = v.string,LocalStoreCodec.isID(s) else { throw LocalHostFailure.invalidRequest };careerID = s
        } else { careerID = nil }
        switch action {
        case "createLocalCareer":
            _ = try text("careerName",cap:128,nonblank:true);_ = try option("clubOptionID");_ = try option("countryOptionID")
            if d["customClubName"] != nil { _ = try text("customClubName",cap:128,nonblank:true) }
        case "localTeamAdvice":guard LocalMatchRules.supportedFormations.contains(try text("formation",cap:128)) else {throw LocalHostFailure.invalidRequest}
        case "playLocalFirstFriendly","playLocalNextFriendly":
            guard let value = d["selection"],let mode = d["playbackMode"]?.string,LocalPlaybackMode(rawValue:mode) != nil else {throw LocalHostFailure.invalidRequest}
            _ = try LocalGameAction.selection(value)
            if action == "playLocalNextFriendly" { guard let index = d["fixtureIndex"]?.integer, [-3,-2,-1].contains(index) else {throw LocalHostFailure.invalidRequest} }
        case "renewLocalExpiredPlayer":
            _ = try Self.integer(d["selectionKey"]);_ = try Self.integer(d["weeklyWageMinorUnits"],minimum:1);_ = try Self.integer(d["signingFeeMinorUnits"])
            guard (1...5).contains(try Self.integer(d["years"],minimum:1)) else {throw LocalHostFailure.invalidRequest}
        case "releaseLocalExpiredPlayer":_ = try Self.integer(d["selectionKey"])
        case "signLocalTrialist","retainLocalTrialist","releaseLocalTrialist":
            let s = try text("trialistKey",cap:50);guard s.range(of:"^[A-Za-z0-9._-]{1,50}$",options:.regularExpression) != nil else {throw LocalHostFailure.invalidRequest}
        default:break
        }
    }
    static func integer(_ value:LocalJSONValue?,minimum:Int64 = 0)throws->Int64 {
        guard let n = value?.integer,n >= minimum,n <= LocalStoreCodec.maximumRevision else {throw LocalHostFailure.invalidRequest};return n
    }
    func text(_ key:String,cap:Int,nonblank:Bool = false)throws->String {
        guard let s = fields[key]?.string,!s.isEmpty,s.utf8.count <= cap,!nonblank || !s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {throw LocalHostFailure.invalidRequest};return s
    }
    func option(_ key:String)throws->String {
        let s = try text(key,cap:128);guard s.range(of:"^[A-Za-z0-9._:-]{1,128}$",options:.regularExpression) != nil else {throw LocalHostFailure.invalidRequest};return s
    }
    func gameAction(resolver:LocalSetupResolver)throws->LocalGameAction {
        func n(_ k:String)throws->Int {Int(try Self.integer(fields[k]))}
        switch action {
        case "createLocalCareer":
            let result = try resolver.resolve(clubID:option("clubOptionID"),countryID:option("countryOptionID"),customName:fields["customClubName"]?.string)
            return try .create(name:text("careerName",cap:128,nonblank:true),club:result.club,country:result.country)
        case "playLocalFirstFriendly":return try .play(selection:LocalGameAction.selection(fields["selection"]!),mode:LocalPlaybackMode(rawValue:text("playbackMode",cap:32))!)
        case "playLocalNextFriendly":
            guard let index = fields["fixtureIndex"]?.integer, [-3,-2,-1].contains(index) else {throw LocalHostFailure.invalidRequest}
            return try .playNext(fixtureIndex:Int(index),selection:LocalGameAction.selection(fields["selection"]!),mode:LocalPlaybackMode(rawValue:text("playbackMode",cap:32))!)
        case "processLocalWeekly":return .weekly
        case "acknowledgeLocalWeekly":return .acknowledgeWeekly
        case "renewLocalExpiredPlayer":return try .renew(playerKey:n("selectionKey"),wage:n("weeklyWageMinorUnits"),years:n("years"),fee:n("signingFeeMinorUnits"))
        case "releaseLocalExpiredPlayer":return try .releasePlayer(n("selectionKey"))
        case "signLocalTrialist":return try .signTrialist(text("trialistKey",cap:50))
        case "retainLocalTrialist":return try .retainTrialist(text("trialistKey",cap:50))
        case "releaseLocalTrialist":return try .releaseTrialist(text("trialistKey",cap:50))
        case "keepLocalOffersOpen":return .reviewOffers
        case "saveLocalCareer":return .saveCurrent
        default:throw LocalHostFailure.invalidRequest
        }
    }
}
/// Resolves precisely the IDs emitted by the reviewed Library, preserving source/display semantics.
struct LocalSetupResolver {
    struct Club {let label:String,countryID:String}
    private let clubs:[String:Club],countries:[String:LocalCountryCatalogue.Country],allNames:Set<String>
    init(bundle:GameDataBundle,catalogue:LocalCountryCatalogue)throws {
        var countries:[String:LocalCountryCatalogue.Country] = [:],clubs:[String:Club] = [:],names = Set<String>()
        for row in catalogue.countries {let id = LocalSnapshotAssembler.countryOptionID(row);guard countries[id] == nil else {throw LocalHostFailure.invalidConfiguration};countries[id] = row}
        guard let metadata = bundle.value["club_metadata"]?.object else {throw LocalHostFailure.invalidConfiguration}
        for (source,row) in metadata {names.insert(row["admin_name"]?.string ?? source)}
        for division in GameDataBundle.divisionOrder {
            guard let rows = bundle.value["clubs"]?[division]?.array else {throw LocalHostFailure.invalidConfiguration}
            for row in rows {
                guard let source = row.string,let country = metadata[source]?["country"]?.string else {throw LocalHostFailure.invalidConfiguration}
                let matches = countries.filter{$0.value.playable && $0.value.name == country}
                let id = GameDataBundle.hash(Data(("local-club:v1|"+GameDataBundle.sha256+"|"+source).utf8))
                guard matches.count == 1,clubs[id] == nil else {throw LocalHostFailure.invalidConfiguration}
                clubs[id] = Club(label:metadata[source]?["admin_name"]?.string ?? source,countryID:matches.first!.key)
            }
        }
        self.clubs = clubs;self.countries = countries;allNames = names
    }
    func resolve(clubID:String,countryID:String,customName:String?)throws->(club:String,country:String) {
        guard let country = countries[countryID],country.playable else {throw LocalControllerFailure.invalidInput}
        if clubID == "custom" {
            guard let name = customName,!name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,name.utf8.count <= 128,!allNames.contains(name) else {throw LocalControllerFailure.invalidInput}
            return (name,country.name)
        }
        guard customName == nil,let club = clubs[clubID],club.countryID == countryID else {throw LocalControllerFailure.invalidInput}
        return (club.label,country.name)
    }
}
