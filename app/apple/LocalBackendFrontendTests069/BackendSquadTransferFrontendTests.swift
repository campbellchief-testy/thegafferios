import Foundation
import Darwin

/// Independent data-only Controller coverage for the schema-2 squad/transfer surface.
@main enum BackendSquadTransferFrontendTests069 {
    typealias T=Storage053; typealias V=LocalJSONValue
    static let binding="native069-independent-test"
    static let origin=LocalOrigin(nativeAccountEpoch:"qa069-account",viewEpoch:"qa069-document")
    static var cases:[String]=[]
    static func check(_ v:@autoclosure()throws->Bool,_ label:String)throws{try T.check(try v(),label)}
    static func request(_ action:String,_ fields:[String:V]=[:],bootstrap:Bool=false)throws->LocalBackendFrontendRequest {
        var d=fields;d["version"] = .integer(2);d["binding"] = .string(binding);d["action"] = .string(action)
        if !bootstrap{d["expectedNativeAccountEpoch"] = .string(origin.nativeAccountEpoch);d["expectedViewEpoch"] = .string(origin.viewEpoch)}
        return try LocalBackendFrontendRequest(data:V.object(d).encoded(),binding:binding)
    }
    static func args(_ h:T.Harness,id:String=T.career)throws->[String:V]{["careerID":.string(id),"expectedAccountRevision":.integer(try h.store.library().revision)]}
    static func controller(_ h:T.Harness)throws->LocalBackendFrontendController {
        try LocalBackendFrontendController(store:h.store,authority:h.authority,bundle:GameDataBundle(fileURL:h.assets.repo.appendingPathComponent("app/apple/LocalGameEngine/Resources/next-world-v1.json")),catalogue:h.assets.bootstrap.catalogue,ruleContext:h.assets.bootstrap.context,origin:origin,authorize:{_ in})
    }
    static func value(_ r:LocalBackendFrontendReply)throws->V{try check(r.isSuccess,"success envelope");guard let v=r.wire["value"]else{throw T.Failure.assertion("missing value")};return v}
    static func failure(_ r:LocalBackendFrontendReply,_ code:String,_ disposition:String)throws{try check(!r.isSuccess && r.wire["error"]?["code"] == .string(code) && r.wire["error"]?["disposition"] == .string(disposition),"exact \(code)/\(disposition)")}
    static func exactProjection(_ snapshot:V,_ capture:SQLiteStoreCapture)throws {
        guard let world=capture.currentRecord?.world else{throw T.Failure.assertion("current world")}
        try check(snapshot["economy"] == LocalEconomyViews.project(world),"exact refreshed economy projection")
        let prepared=try LocalPreparedFootballReads.football(world:world)
        let expected:V = .object(["club":prepared["club"]!["club"]!,"squad":prepared["squad"]!,"divisions":prepared["divisions"]!["divisions"]!,"fixtures":prepared["fixtures"]!["fixtures"]!,"calendar":prepared["calendar"]!])
        try check(snapshot["football"] == expected,"exact refreshed football projection")
    }
    static func action(_ c:LocalBackendFrontendController,_ h:T.Harness,_ name:String,_ key:String,_ field:String)async throws->V {
        let before=try h.store.captureCurrent(),calendar=before.currentRecord!.world.state["calendar"],revision=before.account.revision,balance=before.account.balance,ledger=before.account.ledger
        var f=try args(h);f[field] = field=="selectionKey" ? .integer(Int64(key)!) : .string(key)
        let result=await c.execute(try request(name,f),origin:origin),snapshot=try value(result),after=try h.store.captureCurrent()
        try check(result.committed && after.account.revision==revision+2,"\(name) commits exactly one reserve/publish")
        try check(after.account.balance==balance && after.account.ledger==ledger && after.currentRecord!.world.state["calendar"]==calendar,"\(name) changes no credits/calendar/account ledger")
        try exactProjection(snapshot,after);return snapshot
    }
    static func codec()throws {
        let base:[String:V]=["careerID":.string(T.career),"expectedAccountRevision":.integer(3)]
        for (a,f,v) in [("listLocalPlayer","selectionKey",V.integer(0)),("withdrawLocalPlayerListing","selectionKey",.integer(0)),("shortlistLocalPlayer","shortlistKey",.string("player-0")),("removeLocalShortlistPlayer","shortlistKey",.string("player-0")),("acceptLocalIncomingOffer","offerKey",.string("offer-1")),("rejectLocalIncomingOffer","offerKey",.string("offer-1")),("moveLocalPlayerToReserves","selectionKey",.integer(0)),("moveLocalPlayerToMainSquad","selectionKey",.integer(0))] {var x=base;x[f]=v;try check((try request(a,x)).action==a,"codec \(a)")}
        var bad=base;bad["shortlistKey"] = .string("player-01");try T.reject("noncanonical shortlist"){_=try request("shortlistLocalPlayer",bad)}
        bad=base;bad["offerKey"] = .string("bad offer");try T.reject("malformed offer"){_=try request("rejectLocalIncomingOffer",bad)}
        cases.append("eight strict request codecs and malformed rejection")
    }
    static func rejectAndOffice(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create(name:"QA069 reject",seed:18241);let c=try controller(h)
        let opening=try value(await c.execute(try request("resumeLocalCareer"),origin:origin))
        try check(opening["capabilities"]?.object?.count==25 && opening["capabilities"]?["acceptIncomingOffer"] == .bool(true) && opening["capabilities"]?["rejectIncomingOffer"] == .bool(true),"real pending Office cap25")
        guard let offer=opening["economy"]?["incoming_offers"]?.array?.first?["offer_key"]?.string else{throw T.Failure.assertion("real opening offer")}
        _=try await action(c,h,"rejectLocalIncomingOffer",offer,"offerKey")
        let office=try value(await c.execute(try request("resumeLocalCareer"),origin:origin));try check(office["capabilities"]?.object?.count==25 && office["capabilities"]?["acceptIncomingOffer"] == .bool(false),"cap25 refresh after offer decision")
        guard let squad=office["economy"]?["squad_contracts"]?.array,
              let player=squad.first(where:{($0["age"]?.integer ?? 0)>=18 && $0["squad_status"] == .string("main")})?["selection_key"]?.integer,
              let target=office["economy"]?["market"]?.array?.first?["selection_key"]?.integer else{throw T.Failure.assertion("real action targets")}
        _=try await action(c,h,"listLocalPlayer",String(player),"selectionKey");_=try await action(c,h,"withdrawLocalPlayerListing",String(player),"selectionKey")
        _=try await action(c,h,"shortlistLocalPlayer","player-\(target)","shortlistKey");_=try await action(c,h,"removeLocalShortlistPlayer","player-\(target)","shortlistKey")
        _=try await action(c,h,"moveLocalPlayerToReserves",String(player),"selectionKey");_=try await action(c,h,"moveLocalPlayerToMainSquad",String(player),"selectionKey")
        let noWrite=try h.evidence();_=try value(await c.execute(try request("resumeLocalCareer"),origin:origin));try check(try h.evidence()==noWrite,"resume is read only")
        let staleFields:[String:V]=["careerID":.string(T.career),"expectedAccountRevision":.integer(1),"selectionKey":.integer(player)]
        let stale=await c.execute(try request("listLocalPlayer",staleFields),origin:origin);try failure(stale,"staleRevision","rejectedBeforeAcceptance");try check(try h.evidence()==noWrite,"stale request writes nothing")
        let foreign=LocalOrigin(nativeAccountEpoch:origin.nativeAccountEpoch,viewEpoch:"foreign"),wrong=await c.execute(try request("resumeLocalCareer"),origin:foreign);try failure(wrong,"contextInvalid","contextInvalid");try check(try h.evidence()==noWrite,"foreign origin writes nothing")
        cases.append("reject, list-withdraw, shortlist-remove, main-reserves, exact refresh and fences")
    }
    static func acceptAndUncertain(_ assets:T.Assets)async throws {
        let h=try T.Harness(assets);defer{h.close()};_=try h.create(name:"QA069 accept",seed:18241);let c=try controller(h)
        let opening=try value(await c.execute(try request("resumeLocalCareer"),origin:origin))
        guard let offer=opening["economy"]?["incoming_offers"]?.array?.first?["offer_key"]?.string else{throw T.Failure.assertion("accept offer")}
        let accepted=try await action(c,h,"acceptLocalIncomingOffer",offer,"offerKey");try check(accepted["economy"]?["incoming_offers"]?.array?.contains(where:{$0["offer_key"] == .string(offer)}) == false,"accepted offer leaves queue")
        guard let player=accepted["economy"]?["squad_contracts"]?.array?.first(where:{($0["age"]?.integer ?? 0)>=18})?["selection_key"]?.integer else{throw T.Failure.assertion("uncertainty player")}
        h.fault.point = .beforeHeadTransaction;var f=try args(h);f["selectionKey"] = .integer(player)
        let unknown=await c.execute(try request("listLocalPlayer",f),origin:origin);try failure(unknown,"persistenceUnknown","outcomeUnknown")
        let library=try value(await c.execute(try request("localLibrary"),origin:origin));try check(library["capabilities"]?["finishPending"] == .bool(true),"uncertain action exposes Finish")
        let finished=await c.execute(try request("finishLocalPendingAction",["expectedAccountRevision":.integer(1)]),origin:origin);_=try value(finished);try check(!h.authority.hasUnresolvedFrontendOperation,"Finish resolves original action")
        cases.append("separate accept career and original-only uncertainty Finish")
    }
    static func main()async throws {
        setbuf(stdout,nil);guard CommandLine.arguments.count==2 else{throw T.Failure.assertion("usage: frontend069 repo")}
        let assets=try T.Assets(repo:URL(fileURLWithPath:CommandLine.arguments[1]));try codec();try await rejectAndOffice(assets);try await acceptAndUncertain(assets)
        print("PASS069 cases=\(cases.count) assertions=\(T.assertions) noPHP/no-live-profile")
    }
}
