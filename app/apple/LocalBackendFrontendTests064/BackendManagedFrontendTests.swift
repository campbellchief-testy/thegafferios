import Foundation
import Darwin

/// Actual controller envelopes only. Explicit native source INPUT; no PHP expected worlds or proof factory.
@main enum BackendManagedFrontendTests064 {
    typealias T=Storage053
    typealias V=LocalJSONValue
    static let binding="native064-independent-test"
    static let origin=LocalOrigin(nativeAccountEpoch:"qa064-account",viewEpoch:"qa064-document")
    static var stages:[V]=[],cases:[String]=[]
    static func check(_ value:@autoclosure()throws->Bool,_ label:String)throws{try T.check(try value(),label)}
    static func request(_ action:String,_ fields:[String:V]=[:],bootstrap:Bool=false,version:Int64=2)throws->LocalBackendFrontendRequest {
        var d=fields;d["version"] = .integer(version);d["binding"] = .string(binding);d["action"] = .string(action)
        if !bootstrap{d["expectedNativeAccountEpoch"] = .string(origin.nativeAccountEpoch);d["expectedViewEpoch"] = .string(origin.viewEpoch)}
        return try LocalBackendFrontendRequest(data:V.object(d).encoded(),binding:binding)
    }
    static func args(_ h:T.Harness)throws->[String:V] {["careerID":.string(T.career),"expectedAccountRevision":.integer(try h.store.library().revision)]}
    static func record(_ id:String,_ reply:LocalBackendFrontendReply){stages.append(.object(["id":.string(id),"reply":reply.wire]))}
    static func value(_ reply:LocalBackendFrontendReply,_ kind:String)throws->V {
        try check(reply.wire["kind"] == .string(kind),"actual \(kind) envelope, got \(reply.wire["kind"]?.string ?? "nil")")
        guard let result=reply.wire["value"] else{throw T.Failure.assertion("missing public value")};return result
    }
    static func failure(_ reply:LocalBackendFrontendReply,_ code:String,_ disposition:String)throws {
        try check(!reply.isSuccess && reply.wire["error"]?["code"] == .string(code) && reply.wire["error"]?["disposition"] == .string(disposition),"exact failure \(code)/\(disposition)")
    }
    static func controller(_ h:T.Harness,_ authorize:@escaping(LocalOrigin)throws->Void={_ in})throws->LocalBackendFrontendController {
        try LocalBackendFrontendController(store:h.store,authority:h.authority,bundle:GameDataBundle(fileURL:h.assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json")),catalogue:h.assets.bootstrap.catalogue,ruleContext:h.assets.bootstrap.context,origin:origin,authorize:authorize)
    }
    static func codec(_ selection:V)throws {
        print("CASE064 strict general requests and neutral structural admission")
        let base:[String:V]=["careerID":.string(T.career),"expectedAccountRevision":.integer(3)]
        var play=base;play["fixtureIndex"] = .integer(-4);play["selection"]=selection;play["playbackMode"] = .string("instant")
        let parsed=try request("playLocalMatch",play)
        try check(parsed.version==2 && parsed.action=="playLocalMatch","general version2 accepted")
        try T.reject("version1 cannot unlock general action"){_=try request("playLocalMatch",play,version:1)}
        try T.reject("version3 unsupported"){_=try request("localLibrary",version:3)}
        let invalidRevisions:[V]=[.bool(true),.number(3.5),.string("3"),.integer(0)]
        for bad in invalidRevisions {
            var fields=base;fields["expectedAccountRevision"]=bad
            try T.reject("strict command revision"){_=try request("processLocalWeekly",fields)}
        }
        for field in ["source_match","source_weekly","operationID","seed","world"] {
            var fields=base;fields[field] = .string("caller replacement")
            try T.reject("closed native source binding"){_=try request("acknowledgeLocalWeekly",fields)}
        }
        var empty=selection.object!;empty["starting"] = .array([]);empty["bench"] = .array([]);empty["planned_substitutions"] = .array([]);empty["individual_tactics"] = .object([:])
        let neutral=V.object(empty),structural=try LocalBackendFrontendRequest.selection(neutral,requiresXI:false)
        try check(structural.starting.isEmpty && !structural.userControlled,"neutral structural selection is not forged managed XI")
        try T.reject("managed selection still requires actual XI"){_=try LocalBackendFrontendRequest.selection(neutral,requiresXI:true)}
        var duplicate=selection.object!;duplicate["bench"] = .array([selection["starting"]!.array![0]])
        try T.reject("duplicate selection IDs"){_=try LocalBackendFrontendRequest.selection(.object(duplicate),requiresXI:false)}
        var malformed=play;malformed["selection"] = .object(empty.merging(["user_controlled":.bool(false)],uniquingKeysWith:{$1}))
        try T.reject("native-only selection flags prohibited"){_=try request("playLocalMatch",malformed)}
        var renewal=base;renewal["selectionKey"] = .integer(0);renewal["weeklyWageMinorUnits"] = .integer(100);renewal["signingFeeMinorUnits"] = .integer(0);renewal["years"] = .integer(6)
        try T.reject("renewal years closed range"){_=try request("renewLocalExpiredPlayer",renewal)}
        var named=base;named["slotName"] = .string("Before cup final")
        try check((try request("saveLocalNamedSlot",named)).action == "saveLocalNamedSlot","closed named-save action accepted in v2")
        try T.reject("version1 cannot unlock named saves"){_=try request("saveLocalNamedSlot",named,version:1)}
        named["slotName"] = .string(String(repeating:"⚽️",count:41))
        try T.reject("named save scalar limit"){_=try request("saveLocalNamedSlot",named)}
        for action in ["listLocalPlayer","withdrawLocalPlayerListing","moveLocalPlayerToReserves","moveLocalPlayerToMainSquad"] {
            try check((try request(action,base.merging(["selectionKey":.integer(0)],uniquingKeysWith:{$1}))).action==action,"closed player-key action \(action)")
        }
        for action in ["shortlistLocalPlayer","removeLocalShortlistPlayer"] {
            try check((try request(action,base.merging(["shortlistKey":.string("player-0")],uniquingKeysWith:{$1}))).action==action,"closed shortlist action \(action)")
        }
        for action in ["acceptLocalIncomingOffer","rejectLocalIncomingOffer"] {
            try check((try request(action,base.merging(["offerKey":.string("offer-1")],uniquingKeysWith:{$1}))).action==action,"closed offer action \(action)")
        }
        try T.reject("schema1 cannot unlock managed economy"){_=try request("listLocalPlayer",base.merging(["selectionKey":.integer(0)],uniquingKeysWith:{$1}),version:1)}
        try T.reject("noncanonical player shortlist key"){_=try request("shortlistLocalPlayer",base.merging(["shortlistKey":.string("player-01")],uniquingKeysWith:{$1}))}
        try T.reject("empty free shortlist key"){_=try request("shortlistLocalPlayer",base.merging(["shortlistKey":.string("free-")],uniquingKeysWith:{$1}))}
        try T.reject("offer key alphabet"){_=try request("acceptLocalIncomingOffer",base.merging(["offerKey":.string("bad offer")],uniquingKeysWith:{$1}))}
        let bid=base.merging(["selectionKey":.integer(2),"amountMinorUnits":.integer(100_000_000)],uniquingKeysWith:{$1})
        try check((try request("submitLocalTransferBid",bid)).action=="submitLocalTransferBid","closed transfer bid")
        let terms:[String:V]=["weeklyWageMinorUnits":.integer(1_000_000),"years":.integer(3),"signingFeeMinorUnits":.integer(0),"agentFeeMinorUnits":.integer(0),"promisedRole":.string("First team")]
        try check((try request("offerLocalTransferContract",base.merging(terms.merging(["selectionKey":.integer(2)],uniquingKeysWith:{$1}),uniquingKeysWith:{$1}))).action=="offerLocalTransferContract","closed transfer contract")
        try check((try request("offerLocalFreeAgentContract",base.merging(terms.merging(["freeAgentKey":.string("fa-1")],uniquingKeysWith:{$1}),uniquingKeysWith:{$1}))).action=="offerLocalFreeAgentContract","closed free-agent contract")
        for action in ["reopenLocalTransferContract","cancelLocalTransferContract"]{try check((try request(action,base.merging(["selectionKey":.integer(2)],uniquingKeysWith:{$1}))).action==action,"closed transfer decision \(action)")}
        for action in ["negotiateLocalFreeAgent","reopenLocalFreeAgentContract","cancelLocalFreeAgentContract"]{try check((try request(action,base.merging(["freeAgentKey":.string("fa-1")],uniquingKeysWith:{$1}))).action==action,"closed free-agent decision \(action)")}
        try T.reject("schema1 cannot unlock acquisition"){_=try request("submitLocalTransferBid",bid,version:1)}
        try T.reject("bid upper bound"){_=try request("submitLocalTransferBid",base.merging(["selectionKey":.integer(2),"amountMinorUnits":.integer(1_000_000_000_001)],uniquingKeysWith:{$1}))}
        try T.reject("contract role vocabulary"){_=try request("offerLocalTransferContract",base.merging(terms.merging(["selectionKey":.integer(2),"promisedRole":.string("Captain")],uniquingKeysWith:{$1}),uniquingKeysWith:{$1}))}
        try T.reject("empty free-agent key"){_=try request("negotiateLocalFreeAgent",base.merging(["freeAgentKey":.string("")],uniquingKeysWith:{$1}))}
        let ordinaryRenew=base.merging(["selectionKey":.integer(2),"weeklyWageMinorUnits":.integer(1_000_000),"years":.integer(3),"signingFeeMinorUnits":.integer(0)],uniquingKeysWith:{$1})
        try check((try request("renewLocalPlayer",ordinaryRenew)).action=="renewLocalPlayer","ordinary renewal remains a distinct closed action")
        try check((try request("releaseLocalPlayer",base.merging(["selectionKey":.integer(2)],uniquingKeysWith:{$1}))).action=="releaseLocalPlayer","ordinary release remains a distinct closed action")
        try T.reject("schema1 cannot unlock ordinary contracts"){_=try request("renewLocalPlayer",ordinaryRenew,version:1)}
        try T.reject("ordinary renewal wage upper bound"){_=try request("renewLocalPlayer",ordinaryRenew.merging(["weeklyWageMinorUnits":.integer(1_000_000_000_001)],uniquingKeysWith:{$1}))}
        try T.reject("ordinary release player upper bound"){_=try request("releaseLocalPlayer",base.merging(["selectionKey":.integer(1_000_000_000_001)],uniquingKeysWith:{$1}))}
        try check((try request("reallocateLocalWageBudget",base)).action=="reallocateLocalWageBudget","closed wage reallocation action")
        let allocation=base.merging(["allocationDirection":.string("transfer-to-wage"),"weeklyWageMinorUnits":.integer(1)],uniquingKeysWith:{$1})
        try check((try request("allocateLocalBudget",allocation)).action=="allocateLocalBudget","closed directed allocation action")
        try T.reject("schema1 cannot unlock finance allocation"){_=try request("allocateLocalBudget",allocation,version:1)}
        try T.reject("allocation direction vocabulary"){_=try request("allocateLocalBudget",allocation.merging(["allocationDirection":.string("cash-to-wage")],uniquingKeysWith:{$1}))}
        try T.reject("allocation positive amount"){_=try request("allocateLocalBudget",allocation.merging(["weeklyWageMinorUnits":.integer(0)],uniquingKeysWith:{$1}))}
        let trial=base.merging(["position":.string("Centre midfield"),"trialMatches":.integer(2)],uniquingKeysWith:{$1})
        try check((try request("addLocalTrialist",trial)).action=="addLocalTrialist","closed add-trialist action")
        let plan=base.merging(["selectionKey":.integer(2),"position":.string("Centre midfield"),"minutesGoal":.integer(900)],uniquingKeysWith:{$1})
        try check((try request("setLocalDevelopmentPlan",plan)).action=="setLocalDevelopmentPlan","closed development-plan action")
        try T.reject("schema1 cannot unlock youth actions"){_=try request("addLocalTrialist",trial,version:1)}
        try T.reject("trial position vocabulary"){_=try request("addLocalTrialist",trial.merging(["position":.string("Sweeper")],uniquingKeysWith:{$1}))}
        try T.reject("trial length range"){_=try request("addLocalTrialist",trial.merging(["trialMatches":.integer(5)],uniquingKeysWith:{$1}))}
        try T.reject("development minutes range"){_=try request("setLocalDevelopmentPlan",plan.merging(["minutesGoal":.integer(89)],uniquingKeysWith:{$1}))}
        for action in ["advanceLocalUnemployedWeek"]{try check((try request(action,base)).action==action,"closed employment progression \(action)")}
        try check((try request("acknowledgeLocalAppointment",base.merging(["appointmentID":.string("appointment-1")],uniquingKeysWith:{$1}))).action=="acknowledgeLocalAppointment","closed appointment acknowledgement")
        try check((try request("setLocalJobInterest",base.merging(["consideringMoves":.bool(true)],uniquingKeysWith:{$1}))).action=="setLocalJobInterest","real boolean job interest")
        try check((try request("applyLocalJob",base.merging(["clubName":.string("AFC Wimbledon")],uniquingKeysWith:{$1}))).action=="applyLocalJob","closed job application")
        for action in ["respondLocalJobOffer","respondLocalApproach"] {let field=action == "respondLocalJobOffer" ? "offerID":"approachID";try check((try request(action,base.merging([field:.string("job-1"),"accept":.bool(false)],uniquingKeysWith:{$1}))).action==action,"closed employment response \(action)")}
        try T.reject("schema1 cannot unlock employment"){_=try request("advanceLocalUnemployedWeek",base,version:1)}
        try T.reject("employment identifiers use closed ASCII alphabet"){_=try request("respondLocalApproach",base.merging(["approachID":.string("approach 1"),"accept":.bool(true)],uniquingKeysWith:{$1}))}
        try T.reject("employment booleans are not numeric"){_=try request("setLocalJobInterest",base.merging(["consideringMoves":.integer(1)],uniquingKeysWith:{$1}))}
        try check((try request("requestLocalStadium",base.merging(["capacity":.integer(12_345)],uniquingKeysWith:{$1}))).action=="requestLocalStadium","closed stadium request")
        try T.reject("schema1 cannot unlock stadium request"){_=try request("requestLocalStadium",base.merging(["capacity":.integer(12_345)],uniquingKeysWith:{$1}),version:1)}
        for bad in [V.integer(0),.number(12_345.5),.bool(true)]{try T.reject("stadium capacity positive integer"){_=try request("requestLocalStadium",base.merging(["capacity":bad],uniquingKeysWith:{$1}))}}
        let live=base.merging(["fixtureIndex":.integer(-4),"minute":.integer(25),"formation":selection["formation"]!,"lineup":selection["starting"]!,"tactics":selection["tactics"]!],uniquingKeysWith:{$1})
        try check((try request("setLocalLiveFormation",live)).action=="setLocalLiveFormation","closed live formation request")
        try check((try request("makeLocalLiveSubstitution",live.merging(["outgoingPlayerKey":.integer(0),"incomingPlayerKey":.integer(12)],uniquingKeysWith:{$1}))).action=="makeLocalLiveSubstitution","closed live substitution request")
        try T.reject("schema1 cannot unlock live management"){_=try request("setLocalLiveFormation",live,version:1)}
        try T.reject("live minute closed range"){_=try request("setLocalLiveFormation",live.merging(["minute":.integer(121)],uniquingKeysWith:{$1}))}
        var repeated=selection["starting"]!.array!;repeated[10]=repeated[9]
        try T.reject("live lineup requires eleven distinct keys"){_=try request("setLocalLiveFormation",live.merging(["lineup":.array(repeated)],uniquingKeysWith:{$1}))}
        cases.append("strict request and neutral structural versus managed selection")
    }
    static func flow(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()}
        _=try h.create(name:"QA064 Native Career",seed:18241)
        let c=try controller(h),opening=try h.store.captureCurrent()
        let openingReply=await c.execute(try request("resumeLocalCareer"),origin:origin),openingView=try value(openingReply,"snapshot")
        try check(!LocalContinuationRules.offerKeys(opening.currentRecord!.world).isEmpty && openingView["capabilities"]?["keepOffersOpen"] == .bool(true) && openingView["capabilities"]?["playMatch"] == .bool(false),"genuine opening queue blocks match capability")
        let reviewedOpening=await c.execute(try request("keepLocalOffersOpen",args(h)),origin:origin)
        _=try value(reviewedOpening,"snapshot")
        let source=try h.store.captureCurrent(),ledger=source.account.ledger
        try check(LocalContinuationRules.offerKeys(source.currentRecord!.world).isEmpty && source.account.ledger==opening.account.ledger && source.account.balance==opening.account.balance && source.currentRecord!.world.state["calendar"]==opening.currentRecord!.world.state["calendar"],"actual opening flag review removes queue without clocks/credits")
        cases.append("actual opening offer queue and explicit controller review before first match")
        var namedFields=try args(h);namedFields["slotName"] = .string("Before first match")
        let namedReply=await c.execute(try request("saveLocalNamedSlot",namedFields),origin:origin)
        _=try value(namedReply,"snapshot")
        let library=await c.execute(try request("localLibrary",bootstrap:true),origin:origin);record("current-library",library)
        let libraryValue=try value(library,"library")
        try check(libraryValue["capabilities"]?["namedSaveSlots"] == .bool(true) && libraryValue["capabilities"]?["deleteCareer"] == .bool(true) && libraryValue["careers"]?.array?.first?["namedSaveSlots"]?.array?.first?["name"] == .string("Before first match"),"named save metadata and retirement capabilities projected from native capture")
        namedFields=try args(h);namedFields["slotName"] = .string("Before cup final")
        let secondNamed=await c.execute(try request("saveLocalNamedSlot",namedFields),origin:origin);record("named-saved",secondNamed)
        _=try value(secondNamed,"snapshot")
        let office=await c.execute(try request("resumeLocalCareer"),origin:origin);record("office",office)
        let officeValue=try value(office,"snapshot")
        try check(officeValue["schemaVersion"] == .integer(2) && officeValue["capabilities"]?.object?.count==48,"actual schema2/cap48")
        try check(["listPlayer","withdrawListing","shortlistPlayer","removeShortlistPlayer","moveToReserves","moveToMainSquad"].allSatisfy{officeValue["capabilities"]?[$0] == .bool(true)} && officeValue["capabilities"]?["acceptIncomingOffer"] == .bool(false) && officeValue["capabilities"]?["rejectIncomingOffer"] == .bool(false),"ordinary employed Office exposes six managed actions but no offer decision without pending offers")
        try check(officeValue["capabilities"]?["bidPlayer"] == .bool(true) && officeValue["capabilities"]?["negotiateFreeAgent"] == .bool(true),"native market collections expose acquisition entry actions")
        try check(officeValue["capabilities"]?["renewPlayer"] == .bool(true) && officeValue["capabilities"]?["releasePlayer"] == .bool(true),"owned non-expired players expose ordinary contract actions")
        try check(officeValue["capabilities"]?["allocateBudget"] == .bool(true) && officeValue["capabilities"]?["reallocateWageBudget"] == .bool(false),"projected directional headroom enables allocation without inventing a wage shortfall")
        try check(officeValue["capabilities"]?["addTrialist"] == .bool(true) && officeValue["capabilities"]?["setDevelopmentPlan"] == .bool(true),"projected youth capacity and owned prospects expose typed youth actions")
        try check(officeValue["capabilities"]?["setJobInterest"] == .bool(true) && officeValue["capabilities"]?["applyJob"] == .bool(true) && officeValue["capabilities"]?["advanceUnemployedWeek"] == .bool(false),"employed Office exposes only applicable employment actions")
        try check(officeValue["capabilities"]?["requestStadium"] == .bool(true),"valid project-free stadium with cash exposes typed request")
        try check(officeValue["capabilities"]?["playMatch"] == .bool(true) && officeValue["capabilities"]?["playFirstFriendly"] == .bool(false),"general gameplay, old first wrapper disabled")
        let world=source.currentRecord!.world,human=Int(world.state["human_club_key"]!.integer!),formation=world.state["clubs"]!.array![human]["default_formation"]!.string!
        let evidence=try h.evidence();var fields=try args(h);fields["formation"] = .string(formation)
        let adviceReply=await c.execute(try request("localTeamAdvice",fields),origin:origin);record("advice",adviceReply)
        let advice=try value(adviceReply,"advice"),selection=advice["selection"]!
        try check(advice["schemaVersion"] == .integer(2) && advice["careerID"] == .string(T.career) && h.evidence()==evidence,"genuine advice is read-only and exact career")
        try codec(selection)
        var empty=selection.object!;empty["starting"] = .array([]);empty["bench"] = .array([]);empty["individual_tactics"] = .object([:]);empty["planned_substitutions"] = .array([])
        fields=try args(h);fields["fixtureIndex"] = .integer(-4);fields["selection"] = .object(empty);fields["playbackMode"] = .string("full")
        let badManaged=await c.execute(try request("playLocalMatch",fields),origin:origin)
        try failure(badManaged,"invalidSelection","rejectedBeforeAcceptance");try check(h.evidence()==evidence,"managed empty XI rejected without native publication")
        fields["selection"]=selection;fields["fixtureIndex"] = .integer(-3)
        let wrongFixture=await c.execute(try request("playLocalMatch",fields),origin:origin)
        try failure(wrongFixture,"unsupportedProgression","rejectedBeforeAcceptance");try check(h.evidence()==evidence,"wrong next fixture cannot skip sequence")
        fields["fixtureIndex"] = .integer(-4)
        print("INPUT064 one real controller friendly, full playback, actual source selection")
        let matchReply=await c.execute(try request("playLocalMatch",fields),origin:origin);record("match",matchReply)
        let match=try value(matchReply,"snapshot")
        try check(matchReply.committed && match["continuation"] == .string("matchPresentation") && match["presentation"]?.object != nil,"real match presentation")
        guard let live=match["liveManagement"]?.object,let liveLineup=live["lineup"]?.array,let liveTactics=live["tactics"],let liveFormation=live["formation"],let fixture=live["fixture_index"] else{throw T.Failure.assertion("full managed match projects live management")}
        try check(match["capabilities"]?["setLiveFormation"] == .bool(true) && live["version"] == match["careerBlobRevision"],"full current owned match exposes versioned formation management")
        let publicKeys=try liveLineup.map{row in guard let key=row["selection_key"] else{throw T.Failure.assertion("public live lineup key")};return key}
        var liveFields=try args(h);liveFields["fixtureIndex"] = fixture;liveFields["minute"] = .integer(12);liveFields["formation"] = liveFormation;liveFields["lineup"] = .array(publicKeys);liveFields["tactics"] = liveTactics
        let formationReply=await c.execute(try request("setLocalLiveFormation",liveFields),origin:origin),formationSnapshot=try value(formationReply,"snapshot")
        try check(formationReply.committed && formationSnapshot["liveManagement"]?["version"] != live["version"],"live formation commits authoritative latest version")
        try check(formationSnapshot["presentation"] == match["presentation"] && formationSnapshot["report"] == match["report"],"live formation preserves presented report and playback payload")
        let managedCapture=try h.store.captureCurrent()
        try check(match["capabilities"]?["processWeekly"] == .bool(true) && match["capabilities"]?["playMatch"] == .bool(false),"unsettled match cannot advance twice")
        let beforeWeekly=try h.evidence(),premature=await c.execute(try request("acknowledgeLocalWeekly",args(h)),origin:origin)
        try failure(premature,"unsupportedProgression","rejectedBeforeAcceptance");try check(h.evidence()==beforeWeekly,"ACK cannot invent financial settlement")
        let weeklyReply=await c.execute(try request("processLocalWeekly",args(h)),origin:origin);record("weekly",weeklyReply)
        let weekly=try value(weeklyReply,"snapshot"),weeklyCapture=try h.store.captureCurrent()
        try check(weekly["continuation"] == .string("weeklyPresentation") && weekly["weekly"]?.object != nil && weekly["capabilities"]?["acknowledgeWeekly"] == .bool(true),"real weekly presentation and ACK capability")
        try check(weeklyCapture.account.revision==managedCapture.account.revision+2 && weeklyCapture.account.ledger==ledger,"weekly publishes one ordinary game transition, no credit debit")
        guard let tick=weeklyCapture.currentRecord!.world.state["calendar"]?["contract_tick"]?.integer,let cash=weeklyCapture.currentRecord!.world.state["economy"]?["cash_minor_units"]?.integer else{throw T.Failure.assertion("actual clock and finance scalars")}
        let duplicate=await c.execute(try request("processLocalWeekly",args(h)),origin:origin)
        try failure(duplicate,"unsupportedProgression","rejectedBeforeAcceptance");try check(h.store.captureCurrent().sameHead(as:weeklyCapture),"weekly cannot settle twice")
        let ackReply=await c.execute(try request("acknowledgeLocalWeekly",args(h)),origin:origin);record("ack",ackReply)
        let ack=try value(ackReply,"snapshot"),ackCapture=try h.store.captureCurrent()
        try check(ack["weekly"]==weekly["weekly"] && ack["presentation"]==weekly["presentation"] && ackCapture.currentRecord!.world==weeklyCapture.currentRecord!.world,"ACK preserves actual world and public retained report/weekly")
        try check(ackCapture.currentRecord!.world.state["calendar"]?["contract_tick"] == .integer(tick) && ackCapture.currentRecord!.world.state["economy"]?["cash_minor_units"] == .integer(cash) && ackCapture.account.ledger==ledger,"ACK does not tick, finance or debit")
        let requires=try LocalContinuationRules.requiresChoices(ackCapture.currentRecord!.world)
        try check(ack["continuation"] == .string(requires ? "requiredChoices":"office"),"actual queues select continuation")
        cases.append("real Controller advice-match-weekly-ACK phase and economics")
        // This seed's real weekly offer queue must be nonempty, not an invented always-ready Office.
        let keys=try LocalContinuationRules.offerKeys(ackCapture.currentRecord!.world)
        try check(!keys.isEmpty && ack["capabilities"]?["keepOffersOpen"] == .bool(true),"nonvacuous actual KeepOpen queue")
        let keptReply=await c.execute(try request("keepLocalOffersOpen",args(h)),origin:origin);record("offers-reviewed",keptReply)
        _=try value(keptReply,"snapshot");try check(LocalContinuationRules.offerKeys(h.store.resumeCurrent().world).isEmpty && h.store.library().ledger==ledger,"actual flag-only queue resolution, no credit effect")
        let pureEvidence=try h.evidence(),free=await c.execute(try request("resumeLocalCareer"),origin:origin)
        _=try value(free,"snapshot");try check(h.evidence()==pureEvidence,"free schema2 phase Resume has no writes")
        cases.append("actual required offer choice and free phase Resume")
        // Retain an actual original SAVE at its first write boundary; controller shares its authority.
        h.fault.point = .beforeHeadTransaction
        let unknown=await c.execute(try request("saveLocalCareer",args(h)),origin:origin);record("save-unknown",unknown)
        try failure(unknown,"persistenceUnknown","outcomeUnknown")
        let pending=await c.execute(try request("localLibrary"),origin:origin);record("original-pending-library",pending)
        let pendingValue=try value(pending,"library")
        try check(pendingValue["pendingAction"]?["action"] == .string("nativeUncertain") && pendingValue["capabilities"]?["finishPending"] == .bool(true),"same native owner exposes retained original")
        let blocked=await c.execute(try request("keepLocalOffersOpen",args(h)),origin:origin)
        try check(!blocked.isSuccess && h.authority.hasUnresolvedGameOperation,"new request cannot release original debt")
        let finished=await c.execute(try request("finishLocalPendingAction",["expectedAccountRevision":.integer(1)]),origin:origin);record("original-finished",finished)
        _=try value(finished,"snapshot");try check(!h.authority.hasUnresolvedFrontendOperation && h.store.library().ledger==ledger,"explicit original Finish ignores replacement echoed revision")
        cases.append("controller unknown read-debt and original-only Finish")
        let retired=await c.execute(try request("deleteLocalCareer",args(h)),origin:origin)
        record("retired-library",retired)
        let retiredLibrary=try value(retired,"library")
        try check(retired.committed && retiredLibrary["careers"] == .array([]) && retiredLibrary["capabilities"]?["deleteCareer"] == .bool(false),"typed retirement returns archive-safe empty Save Room")
        cases.append("named manual save metadata and typed career retirement")
        let finalEvidence=try h.evidence();c.invalidate()
        let stale=await c.execute(try request("resumeLocalCareer"),origin:origin);try failure(stale,"contextInvalid","contextInvalid")
        try check(h.evidence()==finalEvidence,"invalid document cannot install a new view or write")
        let other=try controller(h),foreign=LocalOrigin(nativeAccountEpoch:origin.nativeAccountEpoch,viewEpoch:"foreign-document")
        let wrong=await other.execute(try request("resumeLocalCareer"),origin:foreign);try failure(wrong,"contextInvalid","contextInvalid")
        cases.append("native document and captured-origin fences")
    }
    static func export(_ path:String,repo:URL)throws {
        let requested=URL(fileURLWithPath:path),base=try T.physical(NSTemporaryDirectory()),parent=try T.physical(requested.deletingLastPathComponent().path)
        guard parent != base,parent.hasPrefix(base+"/"),requested.lastPathComponent=="backend-managed064-public.json" else{throw T.Failure.assertion("fixed physical disposable export")}
        let url=URL(fileURLWithPath:parent,isDirectory:true).appendingPathComponent("backend-managed064-public.json")
        var fragments:[String:V]=[:],packed:[V]=[],inflated:[V]=[]
        for stage in stages {
            guard let row=stage.object,let id=row["id"],let reply=row["reply"]?.object else{throw T.Failure.assertion("exact public stage")}
            if let value=reply["value"]?.object,let kind=reply["kind"] {
                var refs:[String:V]=[:],restored:[String:V]=[:]
                for (key,field) in value {
                    let hash=GameDataBundle.hash(try field.encoded(maximumBytes:32*1024*1024))
                    if let prior=fragments[hash]{try check(prior==field,"public fragment hash collision")}
                    fragments[hash]=field;refs[key] = .string(hash);restored[key]=field
                }
                packed.append(.object(["id":id,"reply":.object(["kind":kind,"valueRefs":.object(refs)])]))
                inflated.append(.object(["id":id,"reply":.object(["kind":kind,"value":.object(restored)])]))
            } else {packed.append(stage);inflated.append(stage)}
        }
        try check(inflated==stages,"lossless public fragment round trip")
        let bytes=try V.object(["format":.string("frontend064-native-public-v2"),"fragments":.object(fragments),"stages":.array(packed)]).encoded(maximumBytes:32*1024*1024)
        let paths=["app/apple/LocalBackendFrontendTests064/BackendManagedFrontendTests.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendController.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendProjection.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendRequest.swift","app/apple/LocalBackendFrontend061/LocalBackendWebBridge.swift","app/apple/LocalBackendAuthority036/LocalBackendAuthority.swift"]
        var pins:[String:V]=[:];for path in paths{pins[path] = .string(GameDataBundle.hash(try Data(contentsOf:repo.appendingPathComponent(path))))}
        let provenance:V = .object(["format":.string("frontend064-native-public-provenance-v1"),"fixture_sha256":.string(GameDataBundle.hash(bytes)),"fixture_bytes":.integer(Int64(bytes.count)),"source_pins":.object(pins),"backend_manifest_sha256":.string(GameDataBundle.hash(try Data(contentsOf:repo.appendingPathComponent("app/apple/LocalBackendBootstrap037/BackendRules-v1.json")))),"private_world_exported":.bool(false),"PHP_comparison":.bool(false),"producer":.string("BackendManagedFrontendTests064"),"cases":.array(cases.map(V.string)),"owned_final_or_neutral_acceptance":.bool(false)])
        try bytes.write(to:url,options:.atomic);try provenance.encoded().write(to:url.deletingLastPathComponent().appendingPathComponent("backend-managed064-provenance.json"),options:.atomic)
        print("EXPORT064 bytes=\(bytes.count) sha256=\(GameDataBundle.hash(bytes)) stages=\(stages.count) fragments=\(fragments.count)")
    }
    static func main()async throws {
        setbuf(stdout,nil);let args=CommandLine.arguments
        guard args.count==2 || (args.count==4 && args[2]=="--export-public") else{throw T.Failure.assertion("usage: managed064 repo [--export-public TEMP/fixed.json]")}
        let repo=URL(fileURLWithPath:args[1]),assets=try T.Assets(repo:repo)
        try await flow(assets)
        if args.count==4{try export(args[3],repo:repo)}
        print("PASS064 cases=\(cases.count) assertions=\(T.assertions) noPHP/no-live-profile")
    }
}
