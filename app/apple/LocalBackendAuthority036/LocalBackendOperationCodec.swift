import Foundation

/// Strict native-only descriptor codec. No selected controller dictionary entrypoint.
internal enum LocalBackendOperationCodec {
    typealias V=LocalJSONValue
    static func text(_ d:[String:V],_ k:String)throws->String {guard let s=d[k]?.string,!s.isEmpty,s.utf8.count<=4096 else{throw LocalBackendFailure.invalidRequest};return s}
    static func integer(_ d:[String:V],_ k:String)throws->Int {guard let n=d[k]?.integer,let v=Int(exactly:n) else{throw LocalBackendFailure.invalidRequest};return v}
    static func boolean(_ d:[String:V],_ k:String)throws->Bool {guard case let .bool(v)?=d[k] else{throw LocalBackendFailure.invalidRequest};return v}
    static func strings(_ d:[String:V],_ k:String)throws->[String] {guard let a=d[k]?.array else{throw LocalBackendFailure.invalidRequest};return try a.map{guard let s=$0.string else{throw LocalBackendFailure.invalidRequest};return s}}
    static func integers(_ d:[String:V],_ k:String)throws->[Int] {guard let a=d[k]?.array else{throw LocalBackendFailure.invalidRequest};return try a.map{guard let n=$0.integer,let i=Int(exactly:n) else{throw LocalBackendFailure.invalidRequest};return i}}
    static func optionalStrings(_ d:[String:V],_ k:String)throws->[String:String]? {if d[k] == .null{return nil};guard let o=d[k]?.object,o.values.allSatisfy({$0.string != nil})else{throw LocalBackendFailure.invalidRequest};return o.mapValues{$0.string!}}
    static func direction(_ d:[String:V],_ k:String)throws->LocalEconomyBudgetDirection {guard let v=LocalEconomyBudgetDirection(rawValue:try text(d,k))else{throw LocalBackendFailure.invalidRequest};return v}
    static func fields(_ value:V,_ keys:Set<String>)throws->[String:V] {try LocalStoreCodec.object(value,keys:keys)}
    static func economy(_ command:LocalEconomyCommand)->V {
        switch command {
        case let .bid(playerKey,amount):return .object(["operation":.string("bid"),"playerKey":.integer(Int64(playerKey)),"amount":.integer(Int64(amount))])
        case let .offerTransferContract(playerKey,weeklyWage,years,signingFee,agentFee,promisedRole):return .object(["operation":.string("offerTransferContract"),"playerKey":.integer(Int64(playerKey)),"weeklyWage":.integer(Int64(weeklyWage)),"years":.integer(Int64(years)),"signingFee":.integer(Int64(signingFee)),"agentFee":.integer(Int64(agentFee)),"promisedRole":.string(promisedRole)])
        case let .reopenTransferContract(playerKey):return .object(["operation":.string("reopenTransferContract"),"playerKey":.integer(Int64(playerKey))])
        case let .cancelTransferContract(playerKey):return .object(["operation":.string("cancelTransferContract"),"playerKey":.integer(Int64(playerKey))])
        case let .renew(playerKey,weeklyWage,years,signingFee):return .object(["operation":.string("renew"),"playerKey":.integer(Int64(playerKey)),"weeklyWage":.integer(Int64(weeklyWage)),"years":.integer(Int64(years)),"signingFee":.integer(Int64(signingFee))])
        case let .releaseExpiredPlayer(playerKey):return .object(["operation":.string("releaseExpiredPlayer"),"playerKey":.integer(Int64(playerKey))])
        case let .releasePlayer(playerKey):return .object(["operation":.string("releasePlayer"),"playerKey":.integer(Int64(playerKey))])
        case let .negotiateFreeAgent(key):return .object(["operation":.string("negotiateFreeAgent"),"key":.string(key)])
        case let .offerFreeAgentContract(key,weeklyWage,years,signingFee,agentFee,promisedRole):return .object(["operation":.string("offerFreeAgentContract"),"key":.string(key),"weeklyWage":.integer(Int64(weeklyWage)),"years":.integer(Int64(years)),"signingFee":.integer(Int64(signingFee)),"agentFee":.integer(Int64(agentFee)),"promisedRole":.string(promisedRole)])
        case let .reopenFreeAgentContract(key):return .object(["operation":.string("reopenFreeAgentContract"),"key":.string(key)])
        case let .cancelFreeAgentContract(key):return .object(["operation":.string("cancelFreeAgentContract"),"key":.string(key)])
        case let .listPlayer(playerKey):return .object(["operation":.string("listPlayer"),"playerKey":.integer(Int64(playerKey))])
        case let .withdrawListing(playerKey):return .object(["operation":.string("withdrawListing"),"playerKey":.integer(Int64(playerKey))])
        case let .acceptOffer(key):return .object(["operation":.string("acceptOffer"),"key":.string(key)])
        case let .rejectOffer(key):return .object(["operation":.string("rejectOffer"),"key":.string(key)])
        case let .shortlistPlayer(key):return .object(["operation":.string("shortlistPlayer"),"key":.string(key)])
        case let .removeShortlistPlayer(key):return .object(["operation":.string("removeShortlistPlayer"),"key":.string(key)])
        case let .reviewOffers(keys):return .object(["operation":.string("reviewOffers"),"keys":.array(keys.map(V.string))])
        case .reallocateWageBudget:return .object(["operation":.string("reallocateWageBudget")])
        case let .allocateBudget(direction,weeklyAmount):return .object(["operation":.string("allocateBudget"),"direction":.string(direction.rawValue),"weeklyAmount":.integer(Int64(weeklyAmount))])
        case .marketTick:return .object(["operation":.string("marketTick")])
        case let .moveToReserves(playerKey):return .object(["operation":.string("moveToReserves"),"playerKey":.integer(Int64(playerKey))])
        case let .moveToMainSquad(playerKey):return .object(["operation":.string("moveToMainSquad"),"playerKey":.integer(Int64(playerKey))])
        }
    }
    static func economy(_ value:V)throws->LocalEconomyCommand {
        guard let raw=value.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"operation") {
        case "bid":let d=try fields(value,["operation","playerKey","amount"]);return try .bid(playerKey:integer(d,"playerKey"),amount:integer(d,"amount"))
        case "offerTransferContract":let d=try fields(value,["operation","playerKey","weeklyWage","years","signingFee","agentFee","promisedRole"]);return try .offerTransferContract(playerKey:integer(d,"playerKey"),weeklyWage:integer(d,"weeklyWage"),years:integer(d,"years"),signingFee:integer(d,"signingFee"),agentFee:integer(d,"agentFee"),promisedRole:text(d,"promisedRole"))
        case "reopenTransferContract":let d=try fields(value,["operation","playerKey"]);return try .reopenTransferContract(playerKey:integer(d,"playerKey"))
        case "cancelTransferContract":let d=try fields(value,["operation","playerKey"]);return try .cancelTransferContract(playerKey:integer(d,"playerKey"))
        case "renew":let d=try fields(value,["operation","playerKey","weeklyWage","years","signingFee"]);return try .renew(playerKey:integer(d,"playerKey"),weeklyWage:integer(d,"weeklyWage"),years:integer(d,"years"),signingFee:integer(d,"signingFee"))
        case "releaseExpiredPlayer":let d=try fields(value,["operation","playerKey"]);return try .releaseExpiredPlayer(playerKey:integer(d,"playerKey"))
        case "releasePlayer":let d=try fields(value,["operation","playerKey"]);return try .releasePlayer(playerKey:integer(d,"playerKey"))
        case "negotiateFreeAgent":let d=try fields(value,["operation","key"]);return try .negotiateFreeAgent(key:text(d,"key"))
        case "offerFreeAgentContract":let d=try fields(value,["operation","key","weeklyWage","years","signingFee","agentFee","promisedRole"]);return try .offerFreeAgentContract(key:text(d,"key"),weeklyWage:integer(d,"weeklyWage"),years:integer(d,"years"),signingFee:integer(d,"signingFee"),agentFee:integer(d,"agentFee"),promisedRole:text(d,"promisedRole"))
        case "reopenFreeAgentContract":let d=try fields(value,["operation","key"]);return try .reopenFreeAgentContract(key:text(d,"key"))
        case "cancelFreeAgentContract":let d=try fields(value,["operation","key"]);return try .cancelFreeAgentContract(key:text(d,"key"))
        case "listPlayer":let d=try fields(value,["operation","playerKey"]);return try .listPlayer(playerKey:integer(d,"playerKey"))
        case "withdrawListing":let d=try fields(value,["operation","playerKey"]);return try .withdrawListing(playerKey:integer(d,"playerKey"))
        case "acceptOffer":let d=try fields(value,["operation","key"]);return try .acceptOffer(key:text(d,"key"))
        case "rejectOffer":let d=try fields(value,["operation","key"]);return try .rejectOffer(key:text(d,"key"))
        case "shortlistPlayer":let d=try fields(value,["operation","key"]);return try .shortlistPlayer(key:text(d,"key"))
        case "removeShortlistPlayer":let d=try fields(value,["operation","key"]);return try .removeShortlistPlayer(key:text(d,"key"))
        case "reviewOffers":let d=try fields(value,["operation","keys"]);return try .reviewOffers(keys:strings(d,"keys"))
        case "reallocateWageBudget":let d=try fields(value,["operation"]);_=d;return .reallocateWageBudget
        case "allocateBudget":let d=try fields(value,["operation","direction","weeklyAmount"]);return try .allocateBudget(direction:direction(d,"direction"),weeklyAmount:integer(d,"weeklyAmount"))
        case "marketTick":let d=try fields(value,["operation"]);_=d;return .marketTick
        case "moveToReserves":let d=try fields(value,["operation","playerKey"]);return try .moveToReserves(playerKey:integer(d,"playerKey"))
        case "moveToMainSquad":let d=try fields(value,["operation","playerKey"]);return try .moveToMainSquad(playerKey:integer(d,"playerKey"))
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func living(_ command:LocalLivingCommand)->V {
        switch command {
        case .advanceUnemployedWeek:return .object(["operation":.string("advanceUnemployedWeek")])
        case .advancePreseasonWeek:return .object(["operation":.string("advancePreseasonWeek")])
        case let .setDevelopmentPlan(playerKey,position,minutesGoal):return .object(["operation":.string("setDevelopmentPlan"),"playerKey":.integer(Int64(playerKey)),"position":.string(position),"minutesGoal":.integer(Int64(minutesGoal))])
        case let .addTrialist(position,trialMatches):return .object(["operation":.string("addTrialist"),"position":.string(position),"trialMatches":.integer(Int64(trialMatches))])
        case let .signTrialist(key):return .object(["operation":.string("signTrialist"),"key":.string(key)])
        case let .retainTrialist(key):return .object(["operation":.string("retainTrialist"),"key":.string(key)])
        case let .releaseTrialist(key):return .object(["operation":.string("releaseTrialist"),"key":.string(key)])
        case let .requestStadium(capacity):return .object(["operation":.string("requestStadium"),"capacity":.integer(Int64(capacity))])
        case let .acknowledgeAppointment(id):return .object(["operation":.string("acknowledgeAppointment"),"id":.string(id)])
        case let .setJobInterest(consideringMoves):return .object(["operation":.string("setJobInterest"),"consideringMoves":.bool(consideringMoves)])
        case let .applyJob(clubName):return .object(["operation":.string("applyJob"),"clubName":.string(clubName)])
        case let .respondJobOffer(id,accept):return .object(["operation":.string("respondJobOffer"),"id":.string(id),"accept":.bool(accept)])
        case let .respondApproach(idOrClubName,accept):return .object(["operation":.string("respondApproach"),"idOrClubName":.string(idOrClubName),"accept":.bool(accept)])
        }
    }
    static func living(_ value:V)throws->LocalLivingCommand {
        guard let raw=value.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"operation") {
        case "advanceUnemployedWeek":let d=try fields(value,["operation"]);_=d;return .advanceUnemployedWeek
        case "advancePreseasonWeek":let d=try fields(value,["operation"]);_=d;return .advancePreseasonWeek
        case "setDevelopmentPlan":let d=try fields(value,["operation","playerKey","position","minutesGoal"]);return try .setDevelopmentPlan(playerKey:integer(d,"playerKey"),position:text(d,"position"),minutesGoal:integer(d,"minutesGoal"))
        case "addTrialist":let d=try fields(value,["operation","position","trialMatches"]);return try .addTrialist(position:text(d,"position"),trialMatches:integer(d,"trialMatches"))
        case "signTrialist":let d=try fields(value,["operation","key"]);return try .signTrialist(key:text(d,"key"))
        case "retainTrialist":let d=try fields(value,["operation","key"]);return try .retainTrialist(key:text(d,"key"))
        case "releaseTrialist":let d=try fields(value,["operation","key"]);return try .releaseTrialist(key:text(d,"key"))
        case "requestStadium":let d=try fields(value,["operation","capacity"]);return try .requestStadium(capacity:integer(d,"capacity"))
        case "acknowledgeAppointment":let d=try fields(value,["operation","id"]);return try .acknowledgeAppointment(id:text(d,"id"))
        case "setJobInterest":let d=try fields(value,["operation","consideringMoves"]);return try .setJobInterest(consideringMoves:boolean(d,"consideringMoves"))
        case "applyJob":let d=try fields(value,["operation","clubName"]);return try .applyJob(clubName:text(d,"clubName"))
        case "respondJobOffer":let d=try fields(value,["operation","id","accept"]);return try .respondJobOffer(id:text(d,"id"),accept:boolean(d,"accept"))
        case "respondApproach":let d=try fields(value,["operation","idOrClubName","accept"]);return try .respondApproach(idOrClubName:text(d,"idOrClubName"),accept:boolean(d,"accept"))
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func decision(_ command:LocalPendingClubDecision)->V {
        switch command {
        case let .renew(playerKey,weeklyWage,years,signingFee):return .object(["operation":.string("renew"),"playerKey":.integer(Int64(playerKey)),"weeklyWage":.integer(Int64(weeklyWage)),"years":.integer(Int64(years)),"signingFee":.integer(Int64(signingFee))])
        case let .releaseExpired(playerKey):return .object(["operation":.string("releaseExpired"),"playerKey":.integer(Int64(playerKey))])
        case let .signTrialist(key):return .object(["operation":.string("signTrialist"),"key":.string(key)])
        case let .retainTrialist(key):return .object(["operation":.string("retainTrialist"),"key":.string(key)])
        case let .releaseTrialist(key):return .object(["operation":.string("releaseTrialist"),"key":.string(key)])
        }
    }
    static func decision(_ value:V)throws->LocalPendingClubDecision {
        guard let raw=value.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"operation") {
        case "renew":let d=try fields(value,["operation","playerKey","weeklyWage","years","signingFee"]);return try .renew(playerKey:integer(d,"playerKey"),weeklyWage:integer(d,"weeklyWage"),years:integer(d,"years"),signingFee:integer(d,"signingFee"))
        case "releaseExpired":let d=try fields(value,["operation","playerKey"]);return try .releaseExpired(playerKey:integer(d,"playerKey"))
        case "signTrialist":let d=try fields(value,["operation","key"]);return try .signTrialist(key:text(d,"key"))
        case "retainTrialist":let d=try fields(value,["operation","key"]);return try .retainTrialist(key:text(d,"key"))
        case "releaseTrialist":let d=try fields(value,["operation","key"]);return try .releaseTrialist(key:text(d,"key"))
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func live(_ command:LocalLiveMatchCommand)->V {
        switch command {
        case let .setFormation(minute,formation,lineup,tactics):return .object(["operation":.string("setFormation"),"minute":.integer(Int64(minute)),"formation":.string(formation),"lineup":.array(lineup.map{.integer(Int64($0))}),"tactics":tactics.map{.object($0.mapValues(V.string))} ?? .null])
        case let .substitution(minute,formation,lineup,outgoing,incoming,tactics):return .object(["operation":.string("substitution"),"minute":.integer(Int64(minute)),"formation":.string(formation),"lineup":.array(lineup.map{.integer(Int64($0))}),"outgoing":.integer(Int64(outgoing)),"incoming":.integer(Int64(incoming)),"tactics":tactics.map{.object($0.mapValues(V.string))} ?? .null])
        }
    }
    static func live(_ value:V)throws->LocalLiveMatchCommand {
        guard let raw=value.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"operation") {
        case "setFormation":let d=try fields(value,["operation","minute","formation","lineup","tactics"]);return try .setFormation(minute:integer(d,"minute"),formation:text(d,"formation"),lineup:integers(d,"lineup"),tactics:optionalStrings(d,"tactics"))
        case "substitution":let d=try fields(value,["operation","minute","formation","lineup","outgoing","incoming","tactics"]);return try .substitution(minute:integer(d,"minute"),formation:text(d,"formation"),lineup:integers(d,"lineup"),outgoing:integer(d,"outgoing"),incoming:integer(d,"incoming"),tactics:optionalStrings(d,"tactics"))
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func selection(_ s:LocalMatchSelection)->V {
        .object(["starting":.array(s.starting.map{.integer(Int64($0))}),"bench":.array(s.bench.map{.integer(Int64($0))}),"formation":.string(s.formation),"mentality":.string(s.mentality),"tactics":.object(s.tactics.mapValues(V.string)),"individual_tactics":.object(Dictionary(uniqueKeysWithValues:s.individualTactics.map{(String($0.key),.object($0.value.mapValues(V.string)))})),"planned_substitutions":.array(s.plannedSubstitutions),"user_controlled":.bool(s.userControlled),"compact_frames":.bool(s.compactFrames)])
    }
    static func selection(_ v:V)throws->LocalMatchSelection {
        let d=try fields(v,["starting","bench","formation","mentality","tactics","individual_tactics","planned_substitutions","user_controlled","compact_frames"])
        guard let raw=d["individual_tactics"]?.object,let planned=d["planned_substitutions"]?.array else{throw LocalBackendFailure.invalidRequest}
        var individual:[Int:[String:String]]=[:]
        for(k,v)in raw {guard let n=Int(k),String(n)==k,let o=v.object,o.values.allSatisfy({$0.string != nil})else{throw LocalBackendFailure.invalidRequest};individual[n]=o.mapValues{$0.string!}}
        guard let tactics=try optionalStrings(d,"tactics")else{throw LocalBackendFailure.invalidRequest}
        return try LocalMatchSelection(starting:integers(d,"starting"),bench:integers(d,"bench"),formation:text(d,"formation"),mentality:text(d,"mentality"),tactics:tactics,individualTactics:individual,plannedSubstitutions:planned,userControlled:boolean(d,"user_controlled"),compactFrames:boolean(d,"compact_frames"))
    }
    static func legacyAction(_ action:LocalLegacyContinuationAction)throws->V {
        switch action {
        case .settleWeekly:return .object(["operation":.string("settle-weekly")])
        case .acknowledgeWeekly:return .object(["operation":.string("acknowledge-weekly")])
        case let .resolve(c):return .object(["operation":.string("resolve"),"decision":decision(c)])
        case let .keepOffersOpen(keys):return .object(["operation":.string("keep-offers-open"),"keys":.array(keys.map(V.string))])
        }
    }
    static func legacyAction(_ value:V)throws->LocalLegacyContinuationAction {
        guard let raw=value.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"operation") {
        case "settle-weekly":_=try fields(value,["operation"]);return .settleWeekly
        case "acknowledge-weekly":_=try fields(value,["operation"]);return .acknowledgeWeekly
        case "resolve":let d=try fields(value,["operation","decision"]);return try .resolve(decision(d["decision"]!))
        case "keep-offers-open":
            let d=try fields(value,["operation","keys"]),keys=try strings(d,"keys")
            guard (1...10).contains(keys.count),Set(keys).count==keys.count,keys.allSatisfy(LocalAcademyDecisions.validKey)else{throw LocalBackendFailure.invalidRequest}
            return .keepOffersOpen(keys)
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func request(_ r:LocalBackendRequest)throws->V {
        switch r {
        case let .create(seed,name,country):return .object(["family":.string("create"),"seed":.integer(seed),"name":.string(name),"country":.string(country)])
        case let .createNamed(seed,careerName,clubName,country):
            try LocalBackendCreationArguments.validateNamedLabels(careerName:careerName,clubName:clubName)
            return .object(["family":.string("create"),"seed":.integer(seed),"career_name":.string(careerName),"club_name":.string(clubName),"country":.string(country)])
        case .save:return .object(["family":.string("save")])
        case let .adoptLegacy(reference):return .object(["family":.string("legacy-adoption"),"source_reference":reference.json])
        case let .legacyContinuation(action):return .object(["family":.string("legacy-continuation"),"action":try legacyAction(action)])
        case let .manualSave(name,date):
            _=try LocalNamedManualSaves.detail(name:name,savedAt:date)
            return .object(["family":.string("manual-save"),"slot_name":.string(name),"saved_at":.string(date)])
        case let .match(index,s,mode):return .object(["family":.string("match"),"fixture_index":.integer(Int64(index)),"selection":selection(s),"mode":.string(mode.rawValue)])
        case let .economy(c):return .object(["family":.string("economy"),"command":economy(c)])
        case let .living(c):return .object(["family":.string("living"),"command":living(c)])
        case let .live(index,c):return .object(["family":.string("live"),"fixture_index":.integer(Int64(index)),"command":live(c)])
        case .completeSeason:return .object(["family":.string("complete-season")])
        case let .weekly(match):return .object(["family":.string("weekly"),"source_match":.string(match)])
        case let .acknowledgePresentation(action):
            switch action {
            case let .weekly(match,weekly):return .object(["family":.string("presentation-acknowledgement"),"mode":.string("weekly"),"source_match":.string(match),"source_weekly":.string(weekly)])
            case let .seasonAdvancedMatch(match):return .object(["family":.string("presentation-acknowledgement"),"mode":.string("season-advanced-match"),"source_match":.string(match)])
            }
        case let .decision(match,weekly,c):return .object(["family":.string("decision"),"source_match":.string(match),"source_weekly":.string(weekly),"command":decision(c)])
        case let .keepOffersOpen(keys):return .object(["family":.string("offer-review"),"keys":.array(keys.map(V.string))])
        }
    }
    static func request(_ v:V)throws->LocalBackendRequest {
        guard let raw=v.object else{throw LocalBackendFailure.invalidRequest}
        switch try text(raw,"family") {
        case "create":
            // Disjoint strict keysets; never default or rewrite a retained legacy request.
            if Set(raw.keys) == ["family","seed","name","country"] {
                let d=try fields(v,["family","seed","name","country"]);guard let seed=d["seed"]?.integer else{throw LocalBackendFailure.invalidRequest};return try .create(seed:seed,name:text(d,"name"),country:text(d,"country"))
            }
            let d=try fields(v,["family","seed","career_name","club_name","country"])
            guard let seed=d["seed"]?.integer else{throw LocalBackendFailure.invalidRequest}
            let careerName=try text(d,"career_name"),clubName=try text(d,"club_name")
            try LocalBackendCreationArguments.validateNamedLabels(careerName:careerName,clubName:clubName)
            return try .createNamed(seed:seed,careerName:careerName,clubName:clubName,country:text(d,"country"))
        case "save":_=try fields(v,["family"]);return .save
        case "legacy-adoption":let d=try fields(v,["family","source_reference"]);return try .adoptLegacy(sourceReference:LocalCareerReference(json:d["source_reference"]!))
        case "legacy-continuation":let d=try fields(v,["family","action"]);return try .legacyContinuation(action:legacyAction(d["action"]!))
        case "manual-save":
            let d=try fields(v,["family","slot_name","saved_at"]),name=try text(d,"slot_name"),date=try text(d,"saved_at")
            _=try LocalNamedManualSaves.detail(name:name,savedAt:date);return .manualSave(slotName:name,savedAt:date)
        case "match":let d=try fields(v,["family","fixture_index","selection","mode"]);guard let mode=LocalPlaybackMode(rawValue:try text(d,"mode"))else{throw LocalBackendFailure.invalidRequest};return try .match(fixtureIndex:integer(d,"fixture_index"),selection:selection(d["selection"]!),mode:mode)
        case "economy":let d=try fields(v,["family","command"]);return try .economy(economy(d["command"]!))
        case "living":let d=try fields(v,["family","command"]);return try .living(living(d["command"]!))
        case "live":let d=try fields(v,["family","fixture_index","command"]);return try .live(fixtureIndex:integer(d,"fixture_index"),command:live(d["command"]!))
        case "complete-season":_=try fields(v,["family"]);return .completeSeason
        case "weekly":let d=try fields(v,["family","source_match"]);return try .weekly(sourceMatch:operation(d,"source_match"))
        case "presentation-acknowledgement":
            switch try text(raw,"mode") {
            case "weekly":let d=try fields(v,["family","mode","source_match","source_weekly"]);return try .acknowledgePresentation(.weekly(sourceMatch:operation(d,"source_match"),sourceWeekly:operation(d,"source_weekly")))
            case "season-advanced-match":let d=try fields(v,["family","mode","source_match"]);return try .acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:operation(d,"source_match")))
            default:throw LocalBackendFailure.invalidRequest
            }
        case "decision":let d=try fields(v,["family","source_match","source_weekly","command"]);return try .decision(sourceMatch:operation(d,"source_match"),sourceWeekly:operation(d,"source_weekly"),decision:decision(d["command"]!))
        case "offer-review":let d=try fields(v,["family","keys"]);return try .keepOffersOpen(keys:strings(d,"keys"))
        default:throw LocalBackendFailure.invalidRequest
        }
    }
    static func operationKey(careerID:String,reservedRevision:Int64)throws->String {
        guard LocalStoreCodec.isID(careerID),reservedRevision>=2,reservedRevision<LocalStoreCodec.maximumRevision else{throw LocalBackendFailure.invalidRequest}
        return "career-\(careerID)-\(reservedRevision)"
    }
    static func operationParts(_ key:String)throws->(career:String,revision:Int64) {
        guard key.hasPrefix("career-"),key.count>44 else{throw LocalBackendFailure.invalidRequest}
        let rest=key.dropFirst(7),id=String(rest.prefix(36)),tail=rest.dropFirst(36)
        guard LocalStoreCodec.isID(id),tail.first == "-",let revision=Int64(tail.dropFirst()),key == (try operationKey(careerID:id,reservedRevision:revision))else{throw LocalBackendFailure.invalidRequest}
        return (id,revision)
    }
    static func operation(_ d:[String:V],_ key:String)throws->String {let s=try text(d,key);_=try operationParts(s);return s}
    static func descriptor(_ d:LocalBackendDescriptor)throws->V {
        let value:V = .object(["native_backend":.integer(1),"snapshot_adapter":.integer(Int64(LocalBackendSnapshotAdapter.version)),"operation_id":.string(d.operationID),"request":try request(d.request),"intent":.string(try d.intent),"rule_fingerprint":.string(d.context.fingerprint),"source_world_sha256":d.sourceWorldHash.map(V.string) ?? .null,"cup_order":.array(d.cupOrder.map(V.string)),"european_order":.array(d.europeanOrder.map(V.string)),"plan_order":.array(d.planOrder.map(V.string)),"rejected_offer_order":.array(d.rejectedOfferOrder.map(V.string))])
        _=try LocalStoreCodec.bytes(value,maximumBytes:LocalCareerRecord.detailLimit);return value
    }
    static func descriptor(_ v:V)throws->LocalBackendDescriptor {
        let d=try fields(v,["native_backend","snapshot_adapter","operation_id","request","intent","rule_fingerprint","source_world_sha256","cup_order","european_order","plan_order","rejected_offer_order"])
        guard d["native_backend"] == .integer(1),d["snapshot_adapter"] == .integer(Int64(LocalBackendSnapshotAdapter.version)),d["source_world_sha256"] == .null || d["source_world_sha256"]?.string.map(LocalStoreCodec.isHash) == true else{throw LocalBackendFailure.incompatibleContext}
        let result=try LocalBackendDescriptor(operationID:operation(d,"operation_id"),request:request(d["request"]!),context:LocalBackendRuleContext(fingerprint:text(d,"rule_fingerprint")),sourceWorldHash:d["source_world_sha256"]?.string,cupOrder:strings(d,"cup_order"),europeanOrder:strings(d,"european_order"),planOrder:strings(d,"plan_order"),rejectedOfferOrder:strings(d,"rejected_offer_order"))
        guard [result.cupOrder,result.europeanOrder,result.planOrder,result.rejectedOfferOrder].allSatisfy({$0.count == Set($0).count})else{throw LocalBackendFailure.invalidEvidence}
        guard d["intent"] == .string(try result.intent) else{throw LocalBackendFailure.invalidEvidence};return result
    }
    static func isBackend(_ value:V)->Bool {value.object?["native_backend"] != nil}
}
