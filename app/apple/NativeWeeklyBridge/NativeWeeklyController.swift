import Foundation
import Security

public actor NativeWeeklyController {
    private final class Session {
        let admission: NativeCommandAdmission
        let port: NativeWeeklyPort
        init(broker:NativeSessionBroker,directory:URL,scope:JournalScope) throws {
            admission = try NativeCommandAdmission(directory:directory,scope:scope);port = NativeWeeklyPort(broker:broker,admission:admission)
        }
    }
    private struct Candidate {
        let observation: WeeklyObservation
        let context: LoadSessionContext
        let viewID: String
        let token: String
        let fence: NativeLoadFence
        let intent: WeeklyIntent
    }
    private let broker: NativeSessionBroker
    private let directory: URL
    private let operationID: ()throws->String
    private var sessions: [String:Session] = [:]
    private var busy = false
    private var candidate: Candidate?
    private var activeFence: NativeLoadFence?
    private var generation = UUID()
    public init(broker:NativeSessionBroker,directory:URL,operationID:@escaping ()throws->String = NativeSecureRandom.operationID) {
        self.broker = broker;self.directory = directory;self.operationID = operationID
    }
    public func invalidateConfirmation() { candidate?.fence.invalidate();candidate = nil;activeFence?.invalidate();generation = UUID() }
    private func session(_ request:CareerWeeklyBridgeRequest,access:NativeLoadAccess) async throws -> (Session,LoadSessionContext) {
        try access.requireValid()
        guard request.accountID == access.accountID,request.epoch == access.epoch else { throw CareerWeeklyFailure.contextChanged }
        let c = await broker.configuration
        let scope = try JournalScope(applicationBase:c.applicationBase,accountID:request.accountID,allowDebugLoopbackHTTP:c.allowsInsecureLoopback)
        let selected: Session
        if let old = sessions[scope.storageKey] { selected = old }
        else { selected = try Session(broker:broker,directory:directory,scope:scope);sessions[scope.storageKey] = selected }
        return (selected,try await selected.port.context(access:access))
    }
    public func perform(_ request:CareerWeeklyBridgeRequest,access:NativeLoadAccess) async throws -> CareerWeeklyBridgeReply {
        let (selected,expected) = try await session(request,access:access)
        if request.action == .check { invalidateConfirmation() }
        guard !busy else { throw CareerWeeklyFailure.busy };busy = true
        defer { busy = false;activeFence?.invalidate();activeFence = nil }
        if let old = candidate,old.context != expected || old.viewID != access.viewID { invalidateConfirmation() }
        do {
            let reply: CareerWeeklyBridgeReply
            switch request.action {
            case .status: reply = try status(request,selected:selected)
            case .begin:
                invalidateConfirmation();let fence = NativeLoadFence();activeFence = fence;let ticket = generation
                guard let source = try selected.admission.journeySource(careerID:request.careerID),source.phase == .due,
                      source.acknowledgementRevision != nil,try selected.admission.weeklySource(careerID:request.careerID) == nil else { throw CareerWeeklyFailure.unresolved }
                let prior = try selected.admission.weeklySnapshot()
                guard prior?.acknowledged != false else { throw CareerWeeklyFailure.unresolved }
                let version = try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access)
                guard request.expectedVersion == version,version >= source.intent.expectedVersion + 1 else { throw CareerWeeklyFailure.versionChanged }
                let intent = try WeeklyIntent(scope:expected.scope,careerID:request.careerID,sourceMatchOperationID:source.intent.operationID,
                    input:["operation_id":operationID(),"expected_version":version])
                guard intent.operationID != prior?.intent.operationID else { throw CareerWeeklyFailure.unavailable }
                let created = try selected.admission.beginWeekly(intent)
                do {
                    let original = try await selected.port.dispatch(created,context:expected,access:access)
                    try fence.requireValid();guard generation == ticket else { throw CareerWeeklyFailure.staleConfirmation }
                    let latest = try await observe(selected,intent:intent,expected:expected,access:access)
                    guard original.effect == latest.receipt.effect,original.completedAt == latest.receipt.completedAt else { throw CareerWeeklyFailure.unavailable }
                    try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                        try selected.admission.acknowledgeWeekly(latest) { try Task.checkCancellation();try fence.requireValid();try access.requireValid() }
                    }
                } catch { try await selected.port.require(expected,access:access) }
                reply = try status(request,selected:selected)
            case .check:
                let ticket = generation
                guard let snapshot = try selected.admission.weeklySnapshot(),!snapshot.acknowledged,
                      snapshot.intent.careerID == request.careerID else { throw CareerWeeklyFailure.unresolved }
                let observed = try await observe(selected,intent:snapshot.intent,expected:expected,access:access)
                guard generation == ticket else { throw CareerWeeklyFailure.staleConfirmation }
                let token = try Self.confirmation()
                candidate = Candidate(observation:observed,context:expected,viewID:access.viewID,token:token,fence:NativeLoadFence(),intent:snapshot.intent)
                reply = CareerWeeklyBridgeReply(request:request,phase:"unknown",reason:"weekly_receipt_ready",confirmation:token)
            case .confirm:
                guard let stored = candidate,stored.context == expected,stored.viewID == access.viewID,stored.token == request.confirmationID,
                      stored.intent.careerID == request.careerID,try selected.admission.weeklySnapshot()?.intent == stored.intent else { throw CareerWeeklyFailure.staleConfirmation }
                activeFence = stored.fence
                try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                    try selected.admission.acknowledgeWeekly(stored.observation) { try Task.checkCancellation();try stored.fence.requireValid();try access.requireValid() }
                }
                candidate = nil;reply = try status(request,selected:selected)
            case .resume:
                guard let source = try selected.admission.weeklySource(careerID:request.careerID),source.phase == .acknowledged else { throw CareerWeeklyFailure.unresolved }
                let intent = source.intent
                guard try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access) == intent.expectedVersion + 1 else { throw CareerWeeklyFailure.versionChanged }
                let receipt = try await selected.port.receipt(intent,context:expected,access:access)
                guard receipt.completed,receipt.effect == source.receipt.effect,receipt.completedAt == source.receipt.completedAt,
                      let accounts = try MatchJSON.parse(receipt.rawJSON)["effect"] as? [String:Any],
                      try selected.admission.weeklySource(careerID:request.careerID) == source,
                      try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access) == intent.expectedVersion + 1 else { throw CareerWeeklyFailure.versionChanged }
                reply = CareerWeeklyBridgeReply(request:request,phase:"confirmed",result:["resultingVersion":intent.expectedVersion + 1,"accounts":accounts])
            }
            try await selected.port.require(expected,access:access);return reply
        } catch {
            if [.check,.confirm].contains(request.action) { invalidateConfirmation() }
            if let safe = error as? CareerWeeklyFailure { throw safe };throw CareerWeeklyFailure.unavailable
        }
    }
    private func status(_ request:CareerWeeklyBridgeRequest,selected:Session) throws -> CareerWeeklyBridgeReply {
        switch try selected.admission.cycleStage(careerID:request.careerID) {
        case .recover(.weekly):return CareerWeeklyBridgeReply(request:request,phase:"unknown",reason:"weekly_check_saved_accounts")
        case .recover,.decision,.review:return CareerWeeklyBridgeReply(request:request,phase:"empty")
        case .blockedOtherCareer,.unavailable:return CareerWeeklyBridgeReply(request:request,phase:"unavailable",reason:"weekly_other_command_pending")
        default:break
        }
        if let global = try selected.admission.weeklySnapshot(),!global.acknowledged {
            guard global.intent.careerID == request.careerID else { return CareerWeeklyBridgeReply(request:request,phase:"unavailable",reason:"weekly_other_career_pending") }
            return CareerWeeklyBridgeReply(request:request,phase:"unknown",reason:"weekly_check_saved_accounts")
        }
        let retained = try selected.admission.weeklySource(careerID:request.careerID)
        let source = try selected.admission.journeySource(careerID:request.careerID)
        // An unacknowledged match (including staged-only handoff) still belongs to match recovery.
        guard retained != nil || source?.phase == .due || source?.phase == .settled else {
            return CareerWeeklyBridgeReply(request:request,phase:"empty")
        }
        do { try selected.admission.requireWeeklyStageAvailable() }
        catch JournalFailure.pendingOutcome { return CareerWeeklyBridgeReply(request:request,phase:"unavailable",reason:"weekly_other_command_pending") }
        if let retained {
            return CareerWeeklyBridgeReply(request:request,phase:retained.phase == .acknowledged ? "confirmed":"unavailable",reason:retained.phase == .acknowledged ? nil:"weekly_acknowledgement_required")
        }
        return CareerWeeklyBridgeReply(request:request,phase:source?.phase == .due ? "due":"unavailable",reason:source?.phase == .due ? nil:"weekly_source_unavailable")
    }
    private func observe(_ selected:Session,intent:WeeklyIntent,expected:LoadSessionContext,access:NativeLoadAccess) async throws -> WeeklyObservation {
        let lookup = try selected.admission.beginWeeklyObservation()
        do {
            let receipt = try await selected.port.receipt(intent,context:expected,access:access)
            guard receipt.completed else { throw CareerWeeklyFailure.unresolved }
            return try selected.admission.observeWeekly(lookup,data:receipt.rawJSON)
        } catch { _ = try? selected.admission.observeWeekly(lookup,data:nil);throw error }
    }
    private static func confirmation() throws -> String {
        var bytes = [UInt8](repeating:0,count:32)
        guard bytes.withUnsafeMutableBytes({SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!)}) == errSecSuccess else { throw CareerWeeklyFailure.unavailable }
        return Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
}
