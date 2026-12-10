import Foundation
import Dispatch

internal struct LocalBackendFrontendReply {
    let wire:LocalJSONValue
    let committed:Bool
    var isSuccess:Bool {wire["kind"] == .string("library") || wire["kind"] == .string("snapshot")}
    static func success(_ kind:String,_ value:LocalJSONValue,committed:Bool=false)->Self {.init(wire:.object(["kind":.string(kind),"value":value]),committed:committed)}
    static func failure(_ code:String,_ disposition:String)->Self {
        let kind=disposition == "rejectedBeforeAcceptance" ? "rejectedBeforeAcceptance":disposition == "outcomeUnknown" ? "outcomeUnknown":"unavailableRead"
        return .init(wire:.object(["kind":.string(kind),"error":.object(["code":.string(code),"disposition":.string(disposition)])]),committed:disposition == "snapshotUnavailable")
    }
    var conversionFailure:Self {isSuccess ? .failure("projectionUnavailable",committed ? "snapshotUnavailable":"readUnavailable"):self}
}

/// One document-facing serial worker borrowing the SAME native backend owner. No constructor opens an account.
internal final class LocalBackendFrontendController:@unchecked Sendable {
    let origin:LocalOrigin
    private let store:LocalSQLiteGameStore,authority:LocalBackendAuthority,catalogue:LocalCountryCatalogue,ruleContext:LocalBackendRuleContext,setup:LocalBackendFrontendSetup
    private let nativeAuthorize:(LocalOrigin)throws->Void
    private let queue=DispatchQueue(label:"gaffer.backend061.commands",qos:.userInitiated)
    private let stateLock=NSLock()
    private var active=true
    init(store:LocalSQLiteGameStore,authority:LocalBackendAuthority,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,ruleContext:LocalBackendRuleContext,origin:LocalOrigin,authorize:@escaping(LocalOrigin)throws->Void)throws {
        guard !origin.nativeAccountEpoch.isEmpty,!origin.viewEpoch.isEmpty,origin.nativeAccountEpoch.utf8.count<=128,origin.viewEpoch.utf8.count<=128 else{throw LocalBackendFrontendFailure.contextInvalid}
        self.store=store;self.authority=authority;self.catalogue=catalogue;self.ruleContext=ruleContext;self.origin=origin;nativeAuthorize=authorize;setup=try LocalBackendFrontendSetup(bundle:bundle,catalogue:catalogue)
    }
    /// Synchronous invalidation; the host retains the original authority independently across document changes.
    func invalidate(){stateLock.lock();active=false;stateLock.unlock()}
    func isCurrent(_ expected:LocalOrigin)->Bool {stateLock.lock();defer{stateLock.unlock()};return active && expected == origin}
    private func authorize(_ expected:LocalOrigin)throws {
        guard isCurrent(expected)else{throw LocalBackendFrontendFailure.contextInvalid}
        // Mandatory native owner/scene admission, no JS selectors and no UI actor wait or IO under stateLock.
        try nativeAuthorize(expected)
    }
    func execute(_ request:LocalBackendFrontendRequest,origin captured:LocalOrigin)async->LocalBackendFrontendReply {
        // Transfer only immutable bytes/strings/epochs; revalidate the exact accepted bytes on the worker.
        let bytes=request.validatedData,binding=request.nativeBinding
        return await withCheckedContinuation { continuation in
            queue.async {
                do {
                    let decoded=try LocalBackendFrontendRequest(data:bytes,binding:binding)
                    continuation.resume(returning:self.run(decoded,origin:captured))
                }catch{continuation.resume(returning:.failure("invalidRequest","rejectedBeforeAcceptance"))}
            }
        }
    }
    private struct Availability {let pending:LocalJSONValue,canSave:Bool}
    private func summary(_ action:String,_ compatibility:String,_ finish:Bool)->LocalJSONValue {.object(["action":.string(action),"compatibility":.string(compatibility),"canFinish":.bool(finish)])}
    private func availability(_ capture:SQLiteStoreCapture)throws->Availability {
        if authority.hasUnresolvedPaidLoad{return Availability(pending:summary("loadLocalCareer","compatible",true),canSave:false)}
        if capture.pendingCleanup != nil{return Availability(pending:summary("deleteCareer","unavailable",false),canSave:false)}
        if let p=capture.account.pending {
            let backend=LocalBackendOperationCodec.isBackend(p.input)
            let compatible:Bool
            if backend{compatible=try LocalBackendOperationCodec.descriptor(p.input).context == ruleContext}else{compatible=false}
            return Availability(pending:summary("game."+p.action.rawValue,backend ? (compatible ? "compatible":"incompatible"):"unavailable",compatible),canSave:false)
        }
        if authority.hasUnresolvedGameOperation{return Availability(pending:summary("nativeUncertain","compatible",true),canSave:false)}
        if authority.hasUnresolvedFrontendOperation{return Availability(pending:summary("deleteCareer","unavailable",false),canSave:false)}
        guard let record=capture.currentRecord else{return Availability(pending:.null,canSave:false)}
        let proof:SQLiteOwnedBackendOperation?
        do{proof=try store.currentBackend(capture:capture)}catch LocalBackendFailure.unavailable{return Availability(pending:summary("legacyAdoption","unavailable",false),canSave:false)}
        guard let proof,proof.descriptor.context == ruleContext else{return Availability(pending:summary("incompatibleContext","incompatible",false),canSave:false)}
        guard record.continuation == .office else{return Availability(pending:summary("required."+record.continuation.rawValue,"unavailable",false),canSave:false)}
        try LocalLegacyContinuation.requireOrdinaryAdmission(request:.save,record:record,currentFamily:proof.descriptor.request.family)
        return Availability(pending:.null,canSave:true)
    }
    private func view(_ capture:SQLiteStoreCapture,origin:LocalOrigin,library:Bool,mutation:Bool=false)throws->LocalBackendFrontendReply {
        let state=try availability(capture)
        let kind:String,value:LocalJSONValue
        if library || capture.currentRecord==nil || state.pending != .null {
            guard !mutation else{throw LocalBackendFrontendFailure.projectionUnavailable}
            kind="library";value=try LocalBackendFrontendProjection.library(capture,origin:origin,setup:setup,pending:state.pending,canSave:state.canSave)
        }else{kind="snapshot";value=try LocalBackendFrontendProjection.snapshot(capture,origin:origin,catalogue:catalogue,canSave:state.canSave)}
        try authorize(origin);try store.requireCurrent(capture);try authorize(origin)
        return .success(kind,value,committed:mutation)
    }
    private func run(_ request:LocalBackendFrontendRequest,origin captured:LocalOrigin)->LocalBackendFrontendReply {
        var committed=false
        do {
            try authorize(captured)
            guard request.origin == captured || (request.action == "localLibrary" && request.origin == nil)else{throw LocalBackendFrontendFailure.contextInvalid}
            switch request.action {
            case "localLibrary":return try view(store.captureCurrent(),origin:captured,library:true)
            case "resumeLocalCareer":return try view(store.captureCurrent(),origin:captured,library:false)
            case "createLocalCareer":
                let expected=request.revision!,capture=try store.captureCurrent(expectedAccountRevision:expected)
                guard try availability(capture).pending == .null else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let options=try setup.resolve(request.fields)
                // One actual native intent: immutable identifiers/seed are chosen once before this authority call.
                let careerID=UUID().uuidString.lowercased(),seed=Int64(UInt16.random(in:UInt16.min...UInt16.max))
                let key=try LocalBackendOperationCodec.operationKey(careerID:careerID,reservedRevision:expected+1)
                let reply=try authority.createNamed(careerID:careerID,operationID:key,expectedAccountRevision:expected,seed:seed,careerName:options.career,clubName:options.club,country:options.country,authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured)
            case "saveLocalCareer":
                let expected=request.revision!,capture=try store.readForAction(careerID:request.careerID!,expectedAccountRevision:expected)
                guard try availability(capture).canSave else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let key=try LocalBackendOperationCodec.operationKey(careerID:request.careerID!,reservedRevision:expected+1)
                let reply=try authority.perform(careerID:request.careerID!,operationID:key,expectedAccountRevision:expected,request:.save,authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured)
            case "loadLocalCareer":
                let capture=try store.captureCurrent(expectedAccountRevision:request.revision!)
                guard try availability(capture).pending == .null else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let reply=try authority.beginPaidLoad(careerID:request.careerID!,expectedAccountRevision:request.revision!,authorize:{try self.authorize(captured)})
                committed=true;return try view(reply.capture,origin:captured,library:false,mutation:true)
            case "finishLocalPendingAction":
                // The echoed revision cannot replace the retained operation/source/paid target. No new intent is assembled.
                if authority.hasUnresolvedPaidLoad {
                    let reply=try authority.finishOriginalPaidLoad(authorize:{try self.authorize(captured)})
                    committed=true;return try view(reply.capture,origin:captured,library:false,mutation:true)
                }
                let reply=try authority.finishPending(authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured)
            default:throw LocalBackendFrontendFailure.unsupportedProgression
            }
        }catch {
            if !isCurrent(captured) || (error as? LocalBackendFrontendFailure).map({if case .contextInvalid=$0{return true};return false}) == true{return .failure("contextInvalid","contextInvalid")}
            if committed{return .failure("projectionUnavailable","snapshotUnavailable")}
            let mutation = !["localLibrary","resumeLocalCareer"].contains(request.action)
            if mutation && authority.hasUnresolvedFrontendOperation{return .failure("persistenceUnknown","outcomeUnknown")}
            return classify(error,mutation:mutation,recovery:request.action == "finishLocalPendingAction")
        }
    }
    private func afterMutation(_ reply:LocalBackendReply,origin:LocalOrigin)throws->LocalBackendFrontendReply {
        let capture=try store.captureCurrent()
        guard capture.currentReference == reply.reference,capture.account.revision == reply.observedAccountRevision else{throw LocalBackendFrontendFailure.projectionUnavailable}
        return try view(capture,origin:origin,library:false,mutation:true)
    }
    private func classify(_ error:Error,mutation:Bool,recovery:Bool)->LocalBackendFrontendReply {
        if let error=error as? LocalStoreFailure {
            switch error {
            case .corrupt:return .failure("corruptStore",recovery ? "recoveryUnavailable":"readUnavailable")
            case .claimUnavailable:return .failure("claimUnavailable",recovery ? "recoveryUnavailable":"readUnavailable")
            case .inaccessible:return .failure("protectedDataUnavailable",recovery ? "recoveryUnavailable":"readUnavailable")
            case .uninitialized:return .failure("uninitializedStore","readUnavailable")
            case .busy:return .failure("busy",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .staleRevision:return .failure("staleRevision",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .noCurrentCareer:return .failure("noCurrentCareer",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .unknownCareer:return .failure("unknownCareer","rejectedBeforeAcceptance")
            case .insufficientCredits:return .failure("insufficientCredits","rejectedBeforeAcceptance")
            case .pendingCommand:return .failure("pendingAction","rejectedBeforeAcceptance")
            case .unsupportedSize,.revisionExhausted:return .failure("unsupportedSize","rejectedBeforeAcceptance")
            case .invalidInput:return .failure("invalidRequest","rejectedBeforeAcceptance")
            case .persistenceFailed:return .failure("recoveryFailed",recovery ? "recoveryUnavailable":"readUnavailable")
            }
        }
        if let error=error as? LocalBackendFrontendFailure {
            switch error {
            case .contextInvalid:return .failure("contextInvalid","contextInvalid")
            case .invalidRequest:return .failure("invalidRequest","rejectedBeforeAcceptance")
            case .unsupportedProgression:return .failure("unsupportedProgression","rejectedBeforeAcceptance")
            case .projectionUnavailable:return .failure("projectionUnavailable","readUnavailable")
            }
        }
        if error is LocalBackendFailure || error is LocalLegacyContinuation.Failure {return .failure(recovery ? "recoveryFailed":"incompatibleRecovery",recovery ? "recoveryUnavailable":"readUnavailable")}
        return .failure("projectionUnavailable","readUnavailable")
    }
}
