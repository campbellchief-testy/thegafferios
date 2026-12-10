import Foundation
import Dispatch

/// Independent actual-controller tests. Claims, faults and roots come only from the data-only053 support.
@main enum BackendFrontendTests061 {
    typealias T=Storage053
    typealias V=LocalJSONValue
    static let binding="native061-independent-test"
    static let origin=LocalOrigin(nativeAccountEpoch:"qa061-account-epoch",viewEpoch:"qa061-document-epoch")
    static var stages:[V]=[]
    static var cases:[String]=[]
    static func check(_ value:@autoclosure()throws->Bool,_ label:String)throws {try T.check(try value(),label)}
    static func test(_ name:String,_ body:()throws->Void)throws {print("CASE \(name)");try body();cases.append(name)}
    static func unavailable(_ e:Error)->Bool {if let error=e as? LocalBackendFailure,case .unavailable=error{return true};return false}
    static func request(_ action:String,_ fields:[String:V]=[:],bootstrap:Bool=false)throws->LocalBackendFrontendRequest {
        var d=fields;d["version"] = .integer(1);d["binding"] = .string(binding);d["action"] = .string(action)
        if !bootstrap{d["expectedNativeAccountEpoch"] = .string(origin.nativeAccountEpoch);d["expectedViewEpoch"] = .string(origin.viewEpoch)}
        return try LocalBackendFrontendRequest(data:V.object(d).encoded(),binding:binding)
    }
    static func record(_ id:String,_ reply:LocalBackendFrontendReply) {stages.append(.object(["id":.string(id),"reply":reply.wire]))}
    static func value(_ reply:LocalBackendFrontendReply,_ kind:String)throws->V {try check(reply.wire["kind"] == .string(kind),"expected actual \(kind) envelope");return reply.wire["value"]!}
    static func failure(_ reply:LocalBackendFrontendReply,_ disposition:String)throws {try check(reply.wire["error"]?["disposition"] == .string(disposition),"exact disposition \(disposition)")}
    static func controller(_ h:T.Harness,_ authorize:@escaping(LocalOrigin)throws->Void={_ in})throws->LocalBackendFrontendController {
        try LocalBackendFrontendController(store:h.store,authority:h.authority,bundle:GameDataBundle(fileURL:h.assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json")),catalogue:h.assets.bootstrap.catalogue,ruleContext:h.assets.bootstrap.context,origin:origin,authorize:authorize)
    }
    static func parseCases()throws {
        try test("closed six-action parser refuses replacement and type-confused requests") {
            for action in ["playLocalFirstFriendly","deleteCareer","nativeSignIn","unknown"] {
                try T.reject("unwired action",accept:{if let error=$0 as? LocalBackendFrontendFailure,case .invalidRequest=error{return true};return false}){_=try request(action)}
            }
            let good=try request("loadLocalCareer",["expectedAccountRevision":.integer(2),"ownedCareerID":.string(T.career)])
            try check(good.action=="loadLocalCareer" && good.careerID==T.career && good.revision==2,"actual parsed load tuple")
            let invalidRevisions:[V] = [.bool(true),.number(2.5),.integer(0),.string("2")]
            for revision in invalidRevisions {
                try T.reject("strict revision",accept:{if let error=$0 as? LocalBackendFrontendFailure,case .invalidRequest=error{return true};return false}){_=try request("loadLocalCareer",["expectedAccountRevision":revision,"ownedCareerID":.string(T.career)])}
            }
            try T.reject("finish forbids replacement target",accept:{if let error=$0 as? LocalBackendFrontendFailure,case .invalidRequest=error{return true};return false}){_=try request("finishLocalPendingAction",["expectedAccountRevision":.integer(2),"ownedCareerID":.string(T.second)])}
            try T.reject("wrong native binding"){_=try LocalBackendFrontendRequest(data:good.validatedData,binding:"different")}
            try T.reject("oversize body"){_=try LocalBackendFrontendRequest(body:["version":1,"binding":binding,"action":"localLibrary","extra":String(repeating:"x",count:32769)],binding:binding)}
            let bootstrap=try request("localLibrary",bootstrap:true);try check(bootstrap.origin==nil,"only library allows bootstrap")
            try T.reject("resume missing origin"){_=try request("resumeLocalCareer",bootstrap:true)}
        }
    }
    static func paidLoadCases(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create();_=try h.create(id:T.second,name:"Second native career")
        var before=try h.store.captureCurrent()
        try test("same-owner paid Load charges once and callback reentry cannot double-debit") {
            var callbackCount=0
            let operation=try LocalBackendOperationCodec.operationKey(careerID:T.career,reservedRevision:before.account.revision+1)
            let result=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{
                callbackCount+=1
                try T.reject("recursive begin",accept:unavailable){_=try h.authority.beginPaidLoad(careerID:T.second,expectedAccountRevision:before.account.revision,authorize:{})}
                try T.reject("recursive finish",accept:unavailable){_=try h.authority.finishOriginalPaidLoad(authorize:{})}
                try T.reject("recursive game finish",accept:unavailable){_=try h.authority.finishPending(authorize:{})}
                try T.reject("recursive game save",accept:unavailable){_=try h.authority.perform(careerID:T.career,operationID:operation,expectedAccountRevision:before.account.revision,request:.save,authorize:{})}
                try T.reject("recursive named save",accept:unavailable){_=try h.authority.saveNamed(careerID:T.career,operationID:operation,expectedAccountRevision:before.account.revision,slotName:"blocked callback",authorize:{})}
                try T.reject("recursive delete",accept:unavailable){_=try h.authority.deleteCareer(careerID:T.second,expectedAccountRevision:before.account.revision,authorize:{})}
                try T.reject("recursive finish deletion",accept:unavailable){_=try h.authority.finishDeletion(authorize:{})}
            })
            try check(callbackCount>=3 && result.completedAccountRevision==before.account.revision+1,"preflight, charging and completion callbacks exercised with exact successor")
            try check(result.capture.account.balance==before.account.balance-1 && result.capture.account.ledger.count==before.account.ledger.count+1,"one actual ledger debit")
            try check(result.capture.currentReference?.careerID==T.career && !h.authority.hasUnresolvedPaidLoad,"actual target/current and cleared only completion")
        }
        before=try h.store.captureCurrent()
        try test("uncommitted fault retains original across reads then explicit finish retries once") {
            h.fault.point = .beforeHeadTransaction
            try T.reject("injected before charge"){_=try h.authority.beginPaidLoad(careerID:T.second,expectedAccountRevision:before.account.revision,authorize:{})}
            let unchanged=try h.store.captureCurrent()
            try check(unchanged.sameHead(as:before) && h.authority.hasUnresolvedPaidLoad,"same head is not successful acknowledgement")
            _=try h.store.library();try check(h.authority.hasUnresolvedPaidLoad,"library does not acknowledge")
            try T.reject("replacement begin",accept:unavailable){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
            try T.reject("game blocked",accept:unavailable){_=try h.perform(.save)}
            try T.reject("delete blocked",accept:unavailable){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
            let completed=try h.authority.finishOriginalPaidLoad(authorize:{})
            try check(completed.capture.account.revision==before.account.revision+1 && completed.capture.account.balance==before.account.balance-1,"original explicit retry one charge")
            try check(completed.capture.currentReference?.careerID==T.second && !h.authority.hasUnresolvedPaidLoad,"fixed original target")
        }
        before=try h.store.captureCurrent()
        try test("charged lost reply exact successor completes without another debit") {
            h.fault.point = .afterHeadCommit
            try T.reject("charged lost reply"){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
            let charged=try h.store.captureCurrent();try check(charged.account.revision==before.account.revision+1 && h.authority.hasUnresolvedPaidLoad,"real committed lost reply boundary")
            let reply=try h.authority.finishOriginalPaidLoad(authorize:{})
            if case .alreadyCompleted=reply.status {}else{throw T.Failure.assertion("not already-completed status")}
            try check(reply.capture.sameHead(as:charged) && reply.capture.account.ledger==charged.account.ledger,"no second charge/revision")
        }
        before=try h.store.captureCurrent()
        try test("pre-admission denial leaves no retained load and no debit") {
            try T.reject("denied first authorization"){_=try h.authority.beginPaidLoad(careerID:T.second,expectedAccountRevision:before.account.revision,authorize:{throw T.Failure.injected})}
            try check(h.store.captureCurrent().sameHead(as:before) && !h.authority.hasUnresolvedPaidLoad,"not accepted before authorization")
        }
        try test("original game uncertainty blocks load before charge") {
            h.fault.point = .afterCandidateCommit
            try T.reject("retain real original save"){_=try h.perform(.save)}
            let pending=try h.store.captureCurrent();try check(pending.account.pending != nil,"real pending original game")
            try T.reject("no load across game pending"){_=try h.authority.beginPaidLoad(careerID:T.second,expectedAccountRevision:pending.account.revision,authorize:{})}
            try check(h.store.captureCurrent().account.ledger==pending.account.ledger && !h.authority.hasUnresolvedPaidLoad,"no load charge/attempt")
            _=try h.authority.finishPending(authorize:{})
        }
    }
    static func deletionGate(_ assets:T.Assets)throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create()
        let before=try h.store.captureCurrent();h.fault.point = .afterHeadCommit
        try test("retained original deletion blocks paid load without a debit") {
            try T.reject("interrupted logical removal"){_=try h.authority.deleteCareer(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
            try T.reject("load cannot bypass deletion uncertainty"){_=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:before.account.revision,authorize:{})}
            try check(!h.authority.hasUnresolvedPaidLoad,"no second uncertainty created")
            _=try h.authority.finishDeletion(authorize:{})
            try check(h.store.library().balance==before.account.balance && h.store.library().ledger==before.account.ledger,"deletion/blocked load no refund or debit")
        }
    }
    static func controllerCases(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()};let c=try controller(h)
        let before=try h.evidence(),empty=try await c.execute(request("localLibrary",bootstrap:true),origin:origin),library=try value(empty,"library")
        record("empty-library",empty)
        try check(h.evidence()==before,"library constructor/read has no persistence effects")
        let countries=library["setup"]!["countryOptions"]!.array!,england=countries.first{$0["label"] == .string("England")}!["optionID"]!
        let creation:[String:V] = ["expectedAccountRevision":library["accountRevision"]!,"careerName":.string("QA061 Career"),"clubOptionID":.string("custom"),"countryOptionID":england,"customClubName":.string("QA061 Native Club")]
        let created=try await c.execute(request("createLocalCareer",creation),origin:origin),office=try value(created,"snapshot");record("created-office-snapshot",created)
        let firstID=office["career"]!["id"]!.string!
        try check(created.committed && office["continuation"] == .string("office") && office["credits"]?["balance"] == .integer(500),"genuine create Office without charge")
        let current=try h.store.captureCurrent(),world=current.currentRecord!.world
        try check(office["careerBlobRevision"] == .integer(current.currentReference!.revision) && office["accountRevision"] == .integer(current.account.revision),"coherent exact capture references")
        let saved=try await c.execute(request("saveLocalCareer",["expectedAccountRevision":office["accountRevision"]!,"careerID":.string(firstID)]),origin:origin),savedValue=try value(saved,"snapshot");record("saved-office-snapshot",saved)
        try check(saved.committed && h.store.captureCurrent().currentRecord!.world==world,"current save changes no world rules")
        let second=try h.create(id:T.second,name:"QA061 Second Career"),two=try await c.execute(request("localLibrary"),origin:origin);record("two-career-library",two)
        let loaded=try await c.execute(request("loadLocalCareer",["expectedAccountRevision":.integer(second.observedAccountRevision),"ownedCareerID":.string(firstID)]),origin:origin),loadedValue=try value(loaded,"snapshot");record("paid-loaded-office-snapshot",loaded)
        try check(loaded.committed && loadedValue["career"]?["id"] == .string(firstID) && loadedValue["credits"]?["balance"] == .integer(499),"actual controller paid selection")
        let loadedLibrary=try await c.execute(request("localLibrary"),origin:origin);record("loaded-current-library",loadedLibrary)
        let evidence=try h.evidence(),resumed=try await c.execute(request("resumeLocalCareer"),origin:origin);record("free-resumed-office",resumed)
        _=try value(resumed,"snapshot");try check(h.evidence()==evidence,"free Resume exact no mutation/debit")
        let revision=try h.store.library().revision;h.fault.point = .beforeHeadTransaction
        let unknown=try await c.execute(request("loadLocalCareer",["expectedAccountRevision":.integer(revision),"ownedCareerID":.string(T.second)]),origin:origin)
        try failure(unknown,"outcomeUnknown");record("uncommitted-load-unknown",unknown)
        let pending=try await c.execute(request("localLibrary"),origin:origin),pendingValue=try value(pending,"library");record("retained-original-paid-load-pending-library",pending)
        try check(pendingValue["pendingAction"]?["action"] == .string("loadLocalCareer") && pendingValue["capabilities"]?["finishPending"] == .bool(true),"truthful original-load capability")
        let finished=try await c.execute(request("finishLocalPendingAction",["expectedAccountRevision":.integer(1)]),origin:origin)
        record("finished-original-paid-load",finished);_=try value(finished,"snapshot");try check(h.store.captureCurrent().currentReference?.careerID==T.second,"echo cannot replace saved target/source")
        // Actual source friendly is used ONLY to obtain a genuine required continuation, never a fabricated report.
        _=try h.authority.beginPaidLoad(careerID:firstID,expectedAccountRevision:h.store.library().revision,authorize:{})
        let source=try h.store.captureCurrent(),selection=try assets.selection(source.currentRecord!.world)
        let match=try h.perform(.match(fixtureIndex:-4,selection:selection,mode:.instant),id:firstID)
        try check(match.record.continuation != .office,"actual kernel produced non-Office continuation")
        _=try h.authority.beginPaidLoad(careerID:T.second,expectedAccountRevision:h.store.library().revision,authorize:{})
        let preNonOffice=try await c.execute(request("localLibrary"),origin:origin);record("before-required-load-library",preNonOffice)
        let beforeLoad=try h.store.captureCurrent(),unavailable=try await c.execute(request("loadLocalCareer",["expectedAccountRevision":.integer(beforeLoad.account.revision),"ownedCareerID":.string(firstID)]),origin:origin)
        try failure(unavailable,"snapshotUnavailable");try check(unavailable.committed,"known committed nonOffice disposition");record("known-committed-nonOffice-view-unavailable",unavailable)
        let afterLoad=try h.store.captureCurrent(),required=try await c.execute(request("resumeLocalCareer"),origin:origin),requiredValue=try value(required,"library");record("free-resumed-required-step-library",required)
        try check(requiredValue["pendingAction"]?["action"] == .string("required."+match.record.continuation.rawValue) && requiredValue["capabilities"]?["finishPending"] == .bool(false),"real required continuation not fake Office/replay")
        try check(h.store.captureCurrent().sameHead(as:afterLoad) && afterLoad.account.balance==beforeLoad.account.balance-1,"free required Resume did not recharge")
        try test("conversion failure preserves committed versus read and fixed uncertainty") {
            try failure(created.conversionFailure,"snapshotUnavailable");try failure(empty.conversionFailure,"readUnavailable")
            try check(unknown.conversionFailure.wire==unknown.wire,"conversion cannot downgrade fixed unknown")
        }
        c.invalidate();let stale=try await c.execute(request("resumeLocalCareer"),origin:origin);try failure(stale,"contextInvalid")
        let changed=LocalOrigin(nativeAccountEpoch:origin.nativeAccountEpoch,viewEpoch:"different-document")
        let c2=try controller(h);let wrong=try await c2.execute(request("resumeLocalCareer"),origin:changed);try failure(wrong,"contextInvalid")
        try check(savedValue["career"]?["id"] == .string(firstID),"actual saved identity retained")
        cases.append("actual controller library/create/save/paid/free/pending/nonOffice/invalidation flow")
    }
    static func export(_ path:String,repo:URL)throws {
        let requested=URL(fileURLWithPath:path),base=try T.physical(NSTemporaryDirectory())
        let parent=try T.physical(requested.deletingLastPathComponent().path)
        guard parent != base,parent.hasPrefix(base+"/"),requested.lastPathComponent == "backend-local061-public.json" else{throw T.Failure.assertion("export only to explicit disposable temp child and fixed filename")}
        let url=URL(fileURLWithPath:parent,isDirectory:true).appendingPathComponent("backend-local061-public.json")
        let value:V = .object(["format":.string("frontend061-native-public-v1"),"stages":.array(stages)])
        let data=try value.encoded(maximumBytes:32*1024*1024),identity=try Data(contentsOf:repo.appendingPathComponent("app/apple/LocalBackendBootstrap037/BackendRules-v1.json"))
        let pinnedPaths=["app/apple/LocalBackendFrontendTests061/BackendFrontendTests.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendController.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendProjection.swift","app/apple/LocalBackendFrontend061/LocalBackendFrontendRequest.swift","app/apple/LocalBackendFrontend061/LocalBackendWebBridge.swift","app/apple/LocalBackendAuthority036/LocalBackendAuthority.swift"]
        var sourcePins:[String:V]=[:]
        for path in pinnedPaths{sourcePins[path] = .string(GameDataBundle.hash(try Data(contentsOf:repo.appendingPathComponent(path))))}
        let provenance:V = .object(["source_pins":.object(sourcePins),"format":.string("frontend061-native-public-provenance-v1"),"fixture_sha256":.string(GameDataBundle.hash(data)),"backend_manifest_sha256":.string(GameDataBundle.hash(identity)),"producer":.string("BackendFrontendTests061"),"cases":.array(cases.map(V.string)),"PHP_comparison":.bool(false),"private_world_exported":.bool(false)])
        try data.write(to:url,options:.atomic);try provenance.encoded().write(to:url.deletingPathExtension().appendingPathExtension("provenance.json"),options:.atomic)
    }
    static func main()async throws {
        setbuf(stdout,nil);let args=CommandLine.arguments
        guard args.count==2 || (args.count==4 && args[2]=="--export-public")else{throw T.Failure.assertion("usage: frontend061-tests repo [--export-public TEMP/path.json]")}
        let repo=URL(fileURLWithPath:args[1]),assets=try T.Assets(repo:repo)
        try parseCases();try paidLoadCases(assets);try deletionGate(assets);try await controllerCases(assets)
        if args.count==4{try export(args[3],repo:repo)}
        print("PASS native frontend061 cases=\(cases.count) assertions=\(T.assertions) noPHP/no-live-profile")
    }
}
