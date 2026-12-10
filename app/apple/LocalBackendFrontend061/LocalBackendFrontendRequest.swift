import Foundation

internal enum LocalBackendFrontendFailure:Error {case invalidRequest,contextInvalid,unsupportedProgression,projectionUnavailable}
/// Closed first-slice protocol. Version/binding/epochs fence a native document, never select an account.
internal struct LocalBackendFrontendRequest {
    let version:Int
    let action:String,origin:LocalOrigin?,revision:Int64?,careerID:String?
    let fields:[String:LocalJSONValue]
    let validatedData:Data,nativeBinding:String
    static let actions:[String:Set<String>] = [
        "localLibrary":[],"resumeLocalCareer":[],
        "createLocalCareer":["expectedAccountRevision","careerName","clubOptionID","countryOptionID"],
        "saveLocalCareer":["expectedAccountRevision","careerID"],
        "loadLocalCareer":["expectedAccountRevision","ownedCareerID"],
        "finishLocalPendingAction":["expectedAccountRevision"]]
    static let generalActions:[String:Set<String>] = actions.merging([
        "saveLocalNamedSlot":["expectedAccountRevision","careerID","slotName"],
        "deleteLocalCareer":["expectedAccountRevision","careerID"],
        "localTeamAdvice":["careerID","expectedAccountRevision","formation"],
        "playLocalMatch":["careerID","expectedAccountRevision","fixtureIndex","selection","playbackMode"],
        "advanceLocalPreseasonWeek":["careerID","expectedAccountRevision"],
        "processLocalWeekly":["careerID","expectedAccountRevision"],"acknowledgeLocalWeekly":["careerID","expectedAccountRevision"],
        "renewLocalExpiredPlayer":["careerID","expectedAccountRevision","selectionKey","weeklyWageMinorUnits","years","signingFeeMinorUnits"],
        "releaseLocalExpiredPlayer":["careerID","expectedAccountRevision","selectionKey"],
        "listLocalPlayer":["careerID","expectedAccountRevision","selectionKey"],"withdrawLocalPlayerListing":["careerID","expectedAccountRevision","selectionKey"],
        "shortlistLocalPlayer":["careerID","expectedAccountRevision","shortlistKey"],"removeLocalShortlistPlayer":["careerID","expectedAccountRevision","shortlistKey"],
        "acceptLocalIncomingOffer":["careerID","expectedAccountRevision","offerKey"],"rejectLocalIncomingOffer":["careerID","expectedAccountRevision","offerKey"],
        "moveLocalPlayerToReserves":["careerID","expectedAccountRevision","selectionKey"],"moveLocalPlayerToMainSquad":["careerID","expectedAccountRevision","selectionKey"],
        "submitLocalTransferBid":["careerID","expectedAccountRevision","selectionKey","amountMinorUnits"],
        "offerLocalTransferContract":["careerID","expectedAccountRevision","selectionKey","weeklyWageMinorUnits","years","signingFeeMinorUnits","agentFeeMinorUnits","promisedRole"],
        "reopenLocalTransferContract":["careerID","expectedAccountRevision","selectionKey"],"cancelLocalTransferContract":["careerID","expectedAccountRevision","selectionKey"],
        "negotiateLocalFreeAgent":["careerID","expectedAccountRevision","freeAgentKey"],
        "offerLocalFreeAgentContract":["careerID","expectedAccountRevision","freeAgentKey","weeklyWageMinorUnits","years","signingFeeMinorUnits","agentFeeMinorUnits","promisedRole"],
        "reopenLocalFreeAgentContract":["careerID","expectedAccountRevision","freeAgentKey"],"cancelLocalFreeAgentContract":["careerID","expectedAccountRevision","freeAgentKey"],
        "renewLocalPlayer":["careerID","expectedAccountRevision","selectionKey","weeklyWageMinorUnits","years","signingFeeMinorUnits"],
        "releaseLocalPlayer":["careerID","expectedAccountRevision","selectionKey"],
        "reallocateLocalWageBudget":["careerID","expectedAccountRevision"],
        "allocateLocalBudget":["careerID","expectedAccountRevision","allocationDirection","weeklyWageMinorUnits"],
        "addLocalTrialist":["careerID","expectedAccountRevision","position","trialMatches"],
        "setLocalDevelopmentPlan":["careerID","expectedAccountRevision","selectionKey","position","minutesGoal"],
        "advanceLocalUnemployedWeek":["careerID","expectedAccountRevision"],
        "acknowledgeLocalAppointment":["careerID","expectedAccountRevision","appointmentID"],
        "setLocalJobInterest":["careerID","expectedAccountRevision","consideringMoves"],
        "applyLocalJob":["careerID","expectedAccountRevision","clubName"],
        "respondLocalJobOffer":["careerID","expectedAccountRevision","offerID","accept"],
        "respondLocalApproach":["careerID","expectedAccountRevision","approachID","accept"],
        "requestLocalStadium":["careerID","expectedAccountRevision","capacity"],
        "setLocalLiveFormation":["careerID","expectedAccountRevision","fixtureIndex","minute","formation","lineup","tactics"],
        "makeLocalLiveSubstitution":["careerID","expectedAccountRevision","fixtureIndex","minute","formation","lineup","tactics","outgoingPlayerKey","incomingPlayerKey"],
        "signLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],"retainLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],"releaseLocalTrialist":["careerID","expectedAccountRevision","trialistKey"],
        "keepLocalOffersOpen":["careerID","expectedAccountRevision"]],uniquingKeysWith:{$1})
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
        guard let d=try LocalJSONValue.decode(data,maximumBytes:32768).object,let rawVersion=d["version"]?.integer,[1,2].contains(rawVersion),d["binding"] == .string(binding),let action=d["action"]?.string,let required=(rawVersion == 1 ? Self.actions:Self.generalActions)[action] else{throw LocalBackendFrontendFailure.invalidRequest}
        version=Int(rawVersion)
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
        switch action {
        case "saveLocalNamedSlot":try LocalNamedManualSaves.validateName(try Self.rawText(d["slotName"],limit:160))
        case "localTeamAdvice":guard LocalMatchRules.supportedFormations.contains(try Self.text(d["formation"],limit:128))else{throw LocalBackendFrontendFailure.invalidRequest}
        case "playLocalMatch":
            guard let index=d["fixtureIndex"]?.integer,index>=(-4),index<=LocalStoreCodec.maximumRevision,let mode=d["playbackMode"]?.string,LocalPlaybackMode(rawValue:mode) != nil,let selection=d["selection"] else{throw LocalBackendFrontendFailure.invalidRequest}
            _=try Self.selection(selection,requiresXI:false)
        case "renewLocalExpiredPlayer":
            _=try Self.integer(d["selectionKey"],minimum:0);_=try Self.integer(d["weeklyWageMinorUnits"]);_=try Self.integer(d["signingFeeMinorUnits"],minimum:0)
            guard let years=d["years"]?.integer,(1...5).contains(years)else{throw LocalBackendFrontendFailure.invalidRequest}
        case "releaseLocalExpiredPlayer","listLocalPlayer","withdrawLocalPlayerListing","moveLocalPlayerToReserves","moveLocalPlayerToMainSquad":_=try Self.integer(d["selectionKey"],minimum:0)
        case "shortlistLocalPlayer","removeLocalShortlistPlayer":
            let key=try Self.rawText(d["shortlistKey"],limit:4096)
            if key.hasPrefix("player-"){let suffix=String(key.dropFirst(7));guard let n=Int64(suffix),n>=0,n<=LocalStoreCodec.maximumRevision,String(n)==suffix else{throw LocalBackendFrontendFailure.invalidRequest}}
            else{guard key.hasPrefix("free-"),key.utf8.count>5 else{throw LocalBackendFrontendFailure.invalidRequest}}
        case "acceptLocalIncomingOffer","rejectLocalIncomingOffer":
            let key=try Self.rawText(d["offerKey"],limit:50);guard key.range(of:"^[A-Za-z0-9._-]{1,50}$",options:.regularExpression) != nil else{throw LocalBackendFrontendFailure.invalidRequest}
        case "submitLocalTransferBid":
            for(key,minimum)in [("selectionKey",Int64(0)),("amountMinorUnits",Int64(1))]{let n=try Self.integer(d[key],minimum:minimum);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}}
        case "offerLocalTransferContract","offerLocalFreeAgentContract":
            if action == "offerLocalTransferContract"{let n=try Self.integer(d["selectionKey"],minimum:0);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}}
            else{_=try Self.rawText(d["freeAgentKey"],limit:4096)}
            for(key,minimum)in [("weeklyWageMinorUnits",Int64(1)),("signingFeeMinorUnits",Int64(0)),("agentFeeMinorUnits",Int64(0))]{let n=try Self.integer(d[key],minimum:minimum);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}}
            guard let years=d["years"]?.integer,(1...5).contains(years),let role=d["promisedRole"]?.string,["Key player","First team","Squad player","Prospect"].contains(role)else{throw LocalBackendFrontendFailure.invalidRequest}
        case "reopenLocalTransferContract","cancelLocalTransferContract":
            let n=try Self.integer(d["selectionKey"],minimum:0);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}
        case "negotiateLocalFreeAgent","reopenLocalFreeAgentContract","cancelLocalFreeAgentContract":_=try Self.rawText(d["freeAgentKey"],limit:4096)
        case "renewLocalPlayer":
            for(key,minimum)in [("selectionKey",Int64(0)),("weeklyWageMinorUnits",Int64(1)),("signingFeeMinorUnits",Int64(0))]{let n=try Self.integer(d[key],minimum:minimum);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}}
            guard let years=d["years"]?.integer,(1...5).contains(years)else{throw LocalBackendFrontendFailure.invalidRequest}
        case "releaseLocalPlayer":let n=try Self.integer(d["selectionKey"],minimum:0);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}
        case "allocateLocalBudget":
            guard let direction=d["allocationDirection"]?.string,["transfer-to-wage","wage-to-transfer"].contains(direction)else{throw LocalBackendFrontendFailure.invalidRequest}
            let n=try Self.integer(d["weeklyWageMinorUnits"],minimum:1);guard n<=1_000_000_000_000 else{throw LocalBackendFrontendFailure.invalidRequest}
        case "addLocalTrialist":
            guard let position=d["position"]?.string,LocalWorldPlayers.positions.contains(position),let matches=d["trialMatches"]?.integer,(1...4).contains(matches)else{throw LocalBackendFrontendFailure.invalidRequest}
        case "setLocalDevelopmentPlan":
            let key=try Self.integer(d["selectionKey"],minimum:0);guard key<=1_000_000_000_000,let position=d["position"]?.string,LocalWorldPlayers.positions.contains(position),let minutes=d["minutesGoal"]?.integer,(90...6000).contains(minutes)else{throw LocalBackendFrontendFailure.invalidRequest}
        case "acknowledgeLocalAppointment","respondLocalJobOffer","respondLocalApproach":
            let field=action == "acknowledgeLocalAppointment" ? "appointmentID":action == "respondLocalJobOffer" ? "offerID":"approachID"
            let id=try Self.rawText(d[field],limit:128);guard id.range(of:"^[A-Za-z0-9._-]{1,128}$",options:.regularExpression) != nil else{throw LocalBackendFrontendFailure.invalidRequest}
            if action != "acknowledgeLocalAppointment"{_=try Self.boolean(d["accept"])}
        case "setLocalJobInterest":_=try Self.boolean(d["consideringMoves"])
        case "applyLocalJob":_=try Self.text(d["clubName"],limit:4096)
        case "requestLocalStadium":guard let capacity=d["capacity"]?.integer,capacity>=1,Int(exactly:capacity) != nil else{throw LocalBackendFrontendFailure.invalidRequest}
        case "setLocalLiveFormation","makeLocalLiveSubstitution":
            guard let fixture=d["fixtureIndex"]?.integer,fixture>=(-4),Int(exactly:fixture) != nil,let minute=d["minute"]?.integer,(0...120).contains(minute),let formation=d["formation"]?.string,LocalMatchRules.supportedFormations.contains(formation),let rows=d["lineup"]?.array,rows.count==11 else{throw LocalBackendFrontendFailure.invalidRequest}
            let lineup=try rows.map{try Self.integer($0,minimum:0)};guard Set(lineup).count==11,lineup.allSatisfy({$0<=Int64((Int.max-11)/37)})else{throw LocalBackendFrontendFailure.invalidRequest}
            guard let tactics=d["tactics"]?.object,Set(tactics.keys)==Set(["positioning","possession","passing","aggression","defence","offside","marking"])else{throw LocalBackendFrontendFailure.invalidRequest}
            do{_=try LocalTeamTactics.normalize(try tactics.mapValues{value in guard let s=value.string else{throw LocalBackendFrontendFailure.invalidRequest};return s})}catch{throw LocalBackendFrontendFailure.invalidRequest}
            if action == "makeLocalLiveSubstitution"{let outgoing=try Self.integer(d["outgoingPlayerKey"],minimum:0),incoming=try Self.integer(d["incomingPlayerKey"],minimum:0);guard outgoing != incoming else{throw LocalBackendFrontendFailure.invalidRequest}}
        case "signLocalTrialist","retainLocalTrialist","releaseLocalTrialist":
            let key=try Self.text(d["trialistKey"],limit:50);guard key.range(of:"^[A-Za-z0-9._-]{1,50}$",options:.regularExpression) != nil else{throw LocalBackendFrontendFailure.invalidRequest}
        default:break
        }
        self.action=action;fields=d;validatedData=data;nativeBinding=binding
    }
    static func integer(_ value:LocalJSONValue?,minimum:Int64=1)throws->Int64 {guard let n=value?.integer,n>=minimum,n<=LocalStoreCodec.maximumRevision else{throw LocalBackendFrontendFailure.invalidRequest};return n}
    static func text(_ value:LocalJSONValue?,limit:Int)throws->String {guard let s=value?.string,!s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,s.utf8.count<=limit else{throw LocalBackendFrontendFailure.invalidRequest};return s}
    static func rawText(_ value:LocalJSONValue?,limit:Int)throws->String {guard let s=value?.string,!s.isEmpty,s.utf8.count<=limit else{throw LocalBackendFrontendFailure.invalidRequest};return s}
    static func boolean(_ value:LocalJSONValue?)throws->Bool {guard case let .bool(result)?=value else{throw LocalBackendFrontendFailure.invalidRequest};return result}
    static func option(_ value:LocalJSONValue?)throws->String {let s=try text(value,limit:128);guard s.range(of:"^[A-Za-z0-9._:-]+$",options:.regularExpression) != nil else{throw LocalBackendFrontendFailure.invalidRequest};return s}
    /// Structural public selection first; managed XI/ownership validation remains mandatory after native fixture admission.
    static func selection(_ value:LocalJSONValue,requiresXI:Bool)throws->LocalMatchSelection {
        if requiresXI {let s=try LocalGameAction.selection(value);return LocalMatchSelection(starting:s.starting,bench:s.bench,formation:s.formation,mentality:s.mentality,tactics:s.tactics,individualTactics:s.individualTactics,plannedSubstitutions:s.plannedSubstitutions,userControlled:true,compactFrames:true)}
        let d=try LocalStoreCodec.object(value,keys:["starting","bench","formation","mentality","tactics","individual_tactics","planned_substitutions"])
        func keys(_ field:String,_ maximum:Int)throws->[Int] {guard let rows=d[field]?.array,rows.count<=maximum else{throw LocalBackendFrontendFailure.invalidRequest};return try rows.map{Int(try integer($0,minimum:0))}}
        let starting=try keys("starting",11),bench=try keys("bench",5),formation=try text(d["formation"],limit:128),mentality=try text(d["mentality"],limit:32)
        let choices=["positioning":["stay-back","push-forward"],"possession":["keep-ball","pass-quickly"],"passing":["short-passes","long-passes"],"aggression":["avoid-injury","go-in-hard"],"defence":["half-pitch","full-pitch"],"offside":["play-safe","offside-trap"],"marking":["zonal","man-to-man"]]
        func tactics(_ value:LocalJSONValue?,complete:Bool)throws->[String:String] {guard let rows=value?.object,(!complete || Set(rows.keys)==Set(choices.keys)) else{throw LocalBackendFrontendFailure.invalidRequest};return try rows.mapValues{v in guard let s=v.string else{throw LocalBackendFrontendFailure.invalidRequest};return s}.reduce(into:[:]){ result,row in guard choices[row.key]?.contains(row.value)==true else{throw LocalBackendFrontendFailure.invalidRequest};result[row.key]=row.value}}
        guard Set(starting+bench).count==starting.count+bench.count,LocalMatchRules.supportedFormations.contains(formation),["defensive","cautious","balanced","attacking","all-out"].contains(mentality),let individual=d["individual_tactics"]?.object,let plans=d["planned_substitutions"]?.array,plans.count<=3 else{throw LocalBackendFrontendFailure.invalidRequest}
        var perPlayer:[Int:[String:String]]=[:]
        for(key,value)in individual {guard let n=Int(key),n>=0,Int64(n)<=LocalStoreCodec.maximumRevision,String(n)==key else{throw LocalBackendFrontendFailure.invalidRequest};perPlayer[n]=try tactics(value,complete:false)}
        var outgoing=Set<Int>(),incoming=Set<Int>()
        for plan in plans {guard let row=plan.object,Set(row.keys).isSubset(of:["outgoing_player_key","incoming_player_key","earliest_minute","new_formation","new_slot_index"]),let out=row["outgoing_player_key"]?.integer,let inc=row["incoming_player_key"]?.integer,let minute=row["earliest_minute"]?.integer,out>=0,out<=LocalStoreCodec.maximumRevision,inc>=0,inc<=LocalStoreCodec.maximumRevision,out != inc,(1...120).contains(minute),outgoing.insert(Int(out)).inserted,incoming.insert(Int(inc)).inserted else{throw LocalBackendFrontendFailure.invalidRequest};if let f=row["new_formation"]{guard let text=f.string,LocalMatchRules.supportedFormations.contains(text)else{throw LocalBackendFrontendFailure.invalidRequest}};if let slot=row["new_slot_index"]{guard let n=slot.integer,(0...10).contains(n)else{throw LocalBackendFrontendFailure.invalidRequest}}}
        return try LocalMatchSelection(starting:starting,bench:bench,formation:formation,mentality:mentality,tactics:tactics(d["tactics"],complete:true),individualTactics:perPlayer,plannedSubstitutions:plans,userControlled:false,compactFrames:true)
    }

}
