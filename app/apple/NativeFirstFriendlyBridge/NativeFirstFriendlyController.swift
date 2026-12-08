import Foundation
import Security

public actor NativeFirstFriendlyController {
    private final class Session {
        let admission: NativeCommandAdmission
        let port: NativeFirstFriendlyPort
        var original: (NativeOriginalMatch, LoadSessionContext, String)?
        init(broker: NativeSessionBroker, directory: URL, scope: JournalScope) throws {
            admission = try NativeCommandAdmission(directory:directory,scope:scope)
            port = NativeFirstFriendlyPort(broker:broker,admission:admission)
        }
    }
    private struct Candidate {
        let observation: MatchObservation
        let context: LoadSessionContext
        let viewID: String
        let token: String
        let fence: NativeLoadFence
        let digest: String
    }
    private let broker: NativeSessionBroker
    private let directory: URL
    private let operationID: () throws -> String
    private var sessions: [String:Session] = [:]
    private var busy = false
    private var candidate: Candidate?
    private var activeFence: NativeLoadFence?
    private var generation = UUID()
    public init(broker: NativeSessionBroker, directory: URL, operationID: @escaping () throws -> String = NativeSecureRandom.operationID) {
        self.broker = broker; self.directory = directory; self.operationID = operationID
    }
    public func invalidateConfirmation() {
        candidate?.fence.invalidate(); candidate = nil; activeFence?.invalidate(); generation = UUID()
    }
    private func session(_ request: CareerMatchBridgeRequest, access: NativeLoadAccess) async throws -> (Session,LoadSessionContext) {
        try access.requireValid()
        guard request.accountID == access.accountID,request.epoch == access.epoch else { throw CareerMatchFailure.contextChanged }
        let configuration = await broker.configuration
        let scope = try JournalScope(applicationBase:configuration.applicationBase,accountID:request.accountID,allowDebugLoopbackHTTP:configuration.allowsInsecureLoopback)
        let selected: Session
        if let old = sessions[scope.storageKey] { selected = old }
        else { selected = try Session(broker:broker,directory:directory,scope:scope); sessions[scope.storageKey] = selected }
        return (selected,try await selected.port.context(access:access))
    }
    public func perform(_ request: CareerMatchBridgeRequest, access: NativeLoadAccess) async throws -> CareerMatchBridgeReply {
        let (selected,expected) = try await session(request,access:access)
        if request.action == .check { invalidateConfirmation() }
        guard !busy else { throw CareerMatchFailure.busy }
        busy = true
        defer { busy = false; activeFence?.invalidate(); activeFence = nil }
        if let old = candidate, old.context != expected || old.viewID != access.viewID { invalidateConfirmation() }
        do {
            let reply: CareerMatchBridgeReply
            switch request.action {
            case .status:
                reply = try status(request,selected:selected)
            case .begin,.beginNext,.beginThird,.beginFourth:
                invalidateConfirmation()
                let actionFence = NativeLoadFence(); activeFence = actionFence
                let ticket = generation
                let version = try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access)
                let old = try selected.admission.matchSnapshot()
                guard old?.acknowledged != false else { throw CareerMatchFailure.unresolved }
                guard request.expectedVersion == version else { throw CareerMatchFailure.versionChanged }
                if request.action == .beginNext || request.action == .beginThird || request.action == .beginFourth {
                    try selected.admission.requireNextMatch(careerID:request.careerID,expectedVersion:version,targetFixtureIndex:request.action.fixtureIndex)
                    try await selected.port.requireNextQueues(careerID:request.careerID,version:version,context:expected,access:access,targetFixtureIndex:request.action.fixtureIndex)
                }
                let intent = try request.intent(scope:expected.scope,operationID:operationID())
                guard intent.expectedVersion == version, intent.operationID != old?.intent.operationID else { throw CareerMatchFailure.versionChanged }
                let created = try selected.admission.beginMatch(intent)
                selected.original = nil
                // Only this direct typed POST return may carry the original user-action authority.
                do {
                    let original = try await selected.port.dispatch(created,context:expected,access:access)
                    selected.original = (original,expected,access.viewID)
                    try actionFence.requireValid()
                    guard generation == ticket else { throw CareerMatchFailure.staleConfirmation }
                    let (observation,summary) = try await observe(selected,intent:intent,expected:expected,access:access)
                    _ = try original.validated(against:summary)
                    try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                        try selected.admission.acknowledgeMatch(observation) {
                            try Task.checkCancellation(); try actionFence.requireValid(); try access.requireValid()
                        }
                    }
                } catch {
                    // Pending remains durable, including predispatch/negative/malformed outcomes. Never POST again.
                    try await selected.port.require(expected,access:access)
                }
                reply = try status(request,selected:selected)
            case .check:
                let ticket = generation
                guard let snapshot = try selected.admission.matchSnapshot(), !snapshot.acknowledged,
                      snapshot.intent.careerID == request.careerID else { throw CareerMatchFailure.unresolved }
                let (observation,_) = try await observe(selected,intent:snapshot.intent,expected:expected,access:access)
                guard generation == ticket else { throw CareerMatchFailure.staleConfirmation }
                let token = try Self.confirmation()
                candidate = Candidate(observation:observation,context:expected,viewID:access.viewID,token:token,fence:NativeLoadFence(),digest:snapshot.intent.digest)
                reply = CareerMatchBridgeReply(request:request,phase:"unknown",reason:"match_receipt_ready",confirmation:token)
            case .confirm:
                guard let stored = candidate,stored.context == expected,stored.viewID == access.viewID,
                      stored.token == request.confirmationID,let snapshot = try selected.admission.matchSnapshot(),
                      snapshot.intent.careerID == request.careerID,snapshot.intent.digest == stored.digest else { throw CareerMatchFailure.staleConfirmation }
                activeFence = stored.fence
                try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch) {
                    try selected.admission.acknowledgeMatch(stored.observation) {
                        try Task.checkCancellation(); try stored.fence.requireValid(); try access.requireValid()
                    }
                }
                candidate = nil
                reply = try status(request,selected:selected)
            case .resume:
                guard let source = try selected.admission.journeySource(careerID:request.careerID),source.phase != .staged,
                      try selected.admission.cycleStage(careerID:request.careerID) == .match(source.intent.expectedVersion+1) else { throw CareerMatchFailure.unresolved }
                let intent = source.intent
                guard try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access) == intent.expectedVersion + 1 else { throw CareerMatchFailure.versionChanged }
                let receipt = try await selected.port.receipt(intent,context:expected,access:access)
                let summary = try await selected.port.summary(intent,receipt:receipt,context:expected,access:access)
                var result: [String:Any] = ["presentation":"compact","resultingVersion":intent.expectedVersion + 1,"summary":summary.object]
                if let (original,context,view) = selected.original, original.intent == intent,context == expected,view == access.viewID {
                    result = ["presentation":"full","resultingVersion":intent.expectedVersion + 1,"match":try original.validated(against:summary)]
                }
                guard try selected.admission.journeySource(careerID:request.careerID) == source,
                      try selected.admission.cycleStage(careerID:request.careerID) == .match(intent.expectedVersion+1),
                      try await selected.port.careerVersion(careerID:request.careerID,context:expected,access:access) == intent.expectedVersion + 1 else { throw CareerMatchFailure.versionChanged }
                reply = CareerMatchBridgeReply(request:request,phase:"confirmed",result:result)
            }
            try await selected.port.require(expected,access:access)
            return reply
        } catch {
            if [.check,.confirm].contains(request.action) { invalidateConfirmation() }
            if let safe = error as? CareerMatchFailure { throw safe }
            throw CareerMatchFailure.unavailable
        }
    }
    private func status(_ request: CareerMatchBridgeRequest, selected: Session) throws -> CareerMatchBridgeReply {
        switch try selected.admission.cycleStage(careerID:request.careerID) {
        case .recover(.match):return CareerMatchBridgeReply(request:request,phase:"unknown",reason:"match_check_saved_result")
        case .match:return CareerMatchBridgeReply(request:request,phase:"confirmed")
        case .blockedOtherCareer,.unavailable:return CareerMatchBridgeReply(request:request,phase:"unavailable",reason:"match_other_command_pending")
        default:return CareerMatchBridgeReply(request:request,phase:"empty")
        }
    }
    private func observe(_ session: Session, intent: MatchIntent, expected: LoadSessionContext, access: NativeLoadAccess) async throws -> (MatchObservation,NativeMatchSummary) {
        let lookup = try session.admission.beginMatchObservation()
        do {
            let receipt = try await session.port.receipt(intent,context:expected,access:access)
            guard receipt.completed else { throw CareerMatchFailure.unresolved }
            let summary = try await session.port.summary(intent,receipt:receipt,context:expected,access:access)
            let observation = try session.admission.observeMatch(lookup,data:receipt.rawJSON)
            return (observation,summary)
        } catch { _ = try? session.admission.observeMatch(lookup,data:nil); throw error }
    }
    private static func confirmation() throws -> String {
        var bytes = [UInt8](repeating:0,count:32)
        guard bytes.withUnsafeMutableBytes({ SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!) }) == errSecSuccess else { throw CareerMatchFailure.unavailable }
        return Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
}
