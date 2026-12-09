import Foundation

public enum LocalControllerReply {
    case library(LocalJSONValue), snapshot(LocalJSONValue), advice(LocalJSONValue)
    case rejectedBeforeAcceptance(String), outcomeUnknown, readUnavailable(String), recoveryUnavailable(String), snapshotUnavailable(String), staleContext
    /// Canonical success wire shape; no failure can be converted into a successful value.
    public var successEnvelope: LocalJSONValue? {
        switch self {
        case let .library(value):return .object(["kind":.string("library"),"value":value])
        case let .snapshot(value):return .object(["kind":.string("snapshot"),"value":value])
        case let .advice(value):return .object(["kind":.string("advice"),"value":value])
        default:return nil
        }
    }
    public var wireEnvelope:LocalJSONValue {
        if let success = successEnvelope { return success }
        let kind:String, code:String, disposition:String
        switch self {
        case let .rejectedBeforeAcceptance(reason):kind = "rejectedBeforeAcceptance";code = reason;disposition = "rejectedBeforeAcceptance"
        case .outcomeUnknown:kind = "outcomeUnknown";code = "persistenceUnknown";disposition = "outcomeUnknown"
        case let .readUnavailable(reason):kind = "unavailableRead";code = reason;disposition = "readUnavailable"
        case let .snapshotUnavailable(reason):kind = "unavailableRead";code = reason;disposition = "snapshotUnavailable"
        case let .recoveryUnavailable(reason):kind = "unavailableRead";code = reason;disposition = "recoveryUnavailable"
        case .staleContext:kind = "unavailableRead";code = "contextInvalid";disposition = "contextInvalid"
        default:preconditionFailure("Successful replies returned above")
        }
        return .object(["kind":.string(kind),"error":.object(["code":.string(code),"disposition":.string(disposition)])])
    }

}

/// Transient original-attempt evidence; never a new durable command/ledger or a client selector.
private enum LocalUncertainAttempt {
    case mutation(source:LocalStoreCapture,command:LocalPendingCommand,result:LocalCareerRecord,reference:LocalCareerReference)
    case load(source:LocalStoreCapture,target:LocalCareerReference)
    case opening(LocalAccountOpeningWitness)

    func proves(_ observed:LocalStoreCapture) -> Bool {
        switch self {
        case let .opening(witness): return witness.matches(observed)
        case let .load(source,target):
            if observed.sameHead(as:source) { return true }
            guard observed.sameNamespace(as:source), observed.account.revision == source.account.revision+1,
                  observed.account.pending == nil, observed.account.balance == source.account.balance-1,
                  observed.account.careers == source.account.careers, observed.account.currentCareerID == target.careerID,
                  observed.currentReference == target else { return false }
            let row = LocalJSONValue.object(["id":.string("load-\(observed.account.revision)"),"revision":.integer(observed.account.revision),"kind":.string("load"),"career_id":.string(target.careerID),"delta":.integer(-1),"balance":.integer(source.account.balance-1)])
            return observed.account.ledger == source.account.ledger+[row]
        case let .mutation(source,command,result,reference):
            guard observed.sameNamespace(as:source) else { return false }
            if observed.sameHead(as:source) {
                return observed.account.pending == nil || (observed.account.pending == command && (observed.stagedRecord == nil || observed.stagedRecord == result))
            }
            guard observed.account.balance == source.account.balance, observed.account.ledger == source.account.ledger else { return false }
            if observed.account.revision == command.reservedRevision {
                return observed.account.pending == command && observed.account.careers == source.account.careers && observed.account.currentCareerID == source.account.currentCareerID && (observed.stagedRecord == nil || observed.stagedRecord == result)
            }
            guard observed.account.revision == command.reservedRevision+1, observed.account.pending == nil,
                  observed.currentReference == reference, observed.currentRecord == result, observed.account.currentCareerID == command.careerID else { return false }
            let expected = (source.account.careers.filter{$0.careerID != command.careerID}+[reference]).sorted{$0.careerID < $1.careerID}
            return observed.account.careers == expected
        }
    }
}

/// Synchronous lifecycle invalidation and finite mutation admission. Never holds its mutex over IO.
public final class LocalContextAuthority {
    private let mutex = NSLock()
    private var origin: LocalOrigin
    private var active = true, inFlight = false
    public init() { origin = LocalOrigin(nativeAccountEpoch:UUID().uuidString,viewEpoch:UUID().uuidString) }
    public func current() -> LocalOrigin { mutex.lock(); defer { mutex.unlock() }; return origin }
    /// True view leave/re-entry changes this even when the durable account revision stays unchanged.
    public func replaceView() -> LocalOrigin { mutex.lock(); defer { mutex.unlock() }; origin = LocalOrigin(nativeAccountEpoch:origin.nativeAccountEpoch,viewEpoch:UUID().uuidString); return origin }
    public func invalidate() { mutex.lock(); active = false; mutex.unlock() }
    func check(_ expected:LocalOrigin) throws { mutex.lock(); defer { mutex.unlock() }; guard active && origin == expected else { throw LocalControllerFailure.staleContext } }
    func begin(_ expected:LocalOrigin) throws { mutex.lock(); defer { mutex.unlock() }; guard active && origin == expected else { throw LocalControllerFailure.staleContext }; guard !inFlight else { throw LocalControllerFailure.busy }; inFlight = true }
    func end() { mutex.lock(); inFlight = false; mutex.unlock() }
    func admit(_ expected:LocalOrigin,steps:[String]) throws -> LocalAdmissionLease {
        mutex.lock(); defer { mutex.unlock() }
        guard active && origin == expected && inFlight else { throw LocalControllerFailure.staleContext }
        return LocalAdmissionLease(steps:steps)
    }
}
/// Cannot be created by clients. Once issued, only its already-admitted ordered steps may complete.
final class LocalAdmissionLease {
    private let mutex = NSLock(); private var steps:[String]
    fileprivate init(steps:[String]) { self.steps = steps }
    func consume(_ step:String) throws {
        mutex.lock(); defer { mutex.unlock() }
        guard steps.first == step else { throw LocalControllerFailure.staleContext }; steps.removeFirst()
    }
}

/// Dedicated off-main synchronous worker; no game computation, file lock or admission mutex spans await.
/// Native identity, Store root and compatibility binding are constructor dependencies, never JS input.
// Mutable state is worker-confined; lifecycle authority is independently mutex-protected.
public final class LocalGameController: @unchecked Sendable {
    public let context: LocalContextAuthority
    private let store:LocalGameStore, bundle:GameDataBundle, catalogue:LocalCountryCatalogue, binding:LocalRuleBinding
    private let queue = DispatchQueue(label:"uk.co.thegaffer.local-controller",qos:.userInitiated)
    private let seed:() throws -> Int64, careerID:() -> String
    // Accessed only on the private worker. Blocks fresh mutations after possibly committed IO.
    private var uncertain:LocalUncertainAttempt?
    private var hasUncertainty:Bool { if case .some = uncertain { return true }; return false }
    public init(store:LocalGameStore,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding,context:LocalContextAuthority = LocalContextAuthority(),seed:@escaping () throws -> Int64 = { Int64.random(in:Int64.min...Int64.max) },careerID:@escaping () -> String = { UUID().uuidString.lowercased() }) {
        self.store = store; self.bundle = bundle; self.catalogue = catalogue; self.binding = binding; self.context = context; self.seed = seed; self.careerID = careerID
    }
    private func run(_ origin:LocalOrigin,_ body:@escaping () -> LocalControllerReply) async -> LocalControllerReply {
        do { try context.begin(origin) } catch { return errorBeforeAcceptance(error) }
        return await withCheckedContinuation { continuation in
            queue.async {
                let result = body()
                let reply:LocalControllerReply
                do { try self.context.check(origin); reply = result } catch { reply = .staleContext }
                self.context.end(); continuation.resume(returning:reply)
            }
        }
    }
    /// Explicit initial identity step only. No implicit grant from library/resume/load.
    public func open(origin:LocalOrigin) async -> LocalControllerReply {
        await run(origin) {
            guard !self.hasUncertainty else { return .outcomeUnknown }
            do {
                let lease = try self.context.admit(origin,steps:["open"])
                var witness:LocalAccountOpeningWitness?
                do { _ = try self.store.openAccount(authorize:{try lease.consume("open")},recordOpening:{witness = $0}) }
                catch {
                    if let witness = witness { self.uncertain = .opening(witness); return .outcomeUnknown }
                    return self.errorBeforeAcceptance(error)
                }
                return self.deliver(origin,library:true,knownCommit:true)
            } catch { return self.errorBeforeAcceptance(error) }
        }
    }
    /// Free reconciliation only: reads/repairs exact durability witness, never computes or acknowledges pending.
    public func inspect(origin:LocalOrigin,library:Bool = false) async -> LocalControllerReply {
        await run(origin) { self.deliver(origin,library:library,reconcile:true) }
    }
    private func deliver(_ origin:LocalOrigin,library:Bool,reconcile:Bool = false,knownCommit:Bool = false) -> LocalControllerReply {
        do {
            try context.check(origin)
            let capture = try store.captureCurrent()
            if reconcile, let attempt = uncertain, !attempt.proves(capture) { return .recoveryUnavailable("recoveryFailed") }
            let value:LocalJSONValue
            let asLibrary = library || capture.currentRecord == nil || capture.account.pending != nil
            if asLibrary { value = try LocalSnapshotAssembler.library(capture,origin:origin,bundle:bundle,catalogue:catalogue,binding:binding) }
            else { value = try LocalSnapshotAssembler.snapshot(capture,origin:origin,catalogue:catalogue,binding:binding) }
            try context.check(origin); try store.requireCurrent(capture); try context.check(origin)
            if reconcile { uncertain = nil }
            return asLibrary ? .library(value) : .snapshot(value)
        } catch LocalControllerFailure.staleContext { return .staleContext }
        catch {
            if reconcile && hasUncertainty { return .recoveryUnavailable(recoveryCode(error)) }
            let code = readCode(error)
            if knownCommit && ["projectionUnavailable","protectedDataUnavailable","staleRevision"].contains(code) { return .snapshotUnavailable(code) }
            return .readUnavailable(code)
        }
    }
    public func perform(_ action:LocalGameAction,careerID:String?,expectedAccountRevision:Int64,origin:LocalOrigin) async -> LocalControllerReply {
        await run(origin) {
            guard !self.hasUncertainty else { return .outcomeUnknown }
            let prepared:LocalPreparedCommit
            do {
                try self.context.check(origin)
                let capture:LocalStoreCapture, id:String
                if action.stored == .createCareer {
                    guard careerID == nil else { throw LocalControllerFailure.invalidInput }
                    capture = try self.store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
                    guard capture.account.pending == nil else { throw LocalStoreFailure.pendingCommand }
                    id = self.careerID()
                } else {
                    guard let handle = careerID else { throw LocalControllerFailure.invalidInput }; id = handle
                    capture = try self.store.readForAction(careerID:handle,expectedAccountRevision:expectedAccountRevision)
                }
                let parameters = try action.parameters(seed:action.stored == .createCareer ? self.seed() : nil,offerKeys:action.stored == .reviewOffers ? LocalContinuationRules.offerKeys(capture.currentRecord!.world) : [])
                let result = try LocalContinuationRules.compute(action:action,source:action.stored == .createCareer ? nil : capture.currentRecord,careerID:id,parameters:parameters,factory:LocalWorldFactory(bundle:self.bundle),catalogue:self.catalogue)
                let input = LocalJSONValue.object(["compatibility":self.binding.json,"parameters":parameters])
                prepared = try self.store.preflight(capture:capture,action:action.stored,careerID:id,input:input,result:result)
            } catch { return self.errorBeforeAcceptance(error) }
            do {
                let attempt = LocalUncertainAttempt.mutation(source:prepared.proofSource,command:prepared.command,result:prepared.result,reference:try prepared.expectedReference())
                let lease = try self.context.admit(origin,steps:["reserve","stage","finish"])
                // From here any Store throw is conservatively outcomeUnknown, including a post-commit throw.
                do {
                    _ = try self.store.reservePrepared(prepared,authorize:{try lease.consume("reserve")})
                    try self.store.stagePrepared(prepared,authorize:{try lease.consume("stage")})
                    _ = try self.store.finish(prepared.command,authorize:{try lease.consume("finish")})
                } catch { self.uncertain = attempt; return .outcomeUnknown }
                return self.deliver(origin,library:false,knownCommit:true)
            } catch { return self.errorBeforeAcceptance(error) }
        }
    }
    /// Explicit original pending recovery. No caller action/terms/selection/handle/seed is accepted.
    public func finishPending(expectedAccountRevision:Int64,origin:LocalOrigin) async -> LocalControllerReply {
        await run(origin) {
            let prepared:LocalPreparedCommit
            do {
                let capture = try self.store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
                if let attempt = self.uncertain, !attempt.proves(capture) { return .recoveryUnavailable("recoveryFailed") }
                guard let command = capture.account.pending else { throw LocalStoreFailure.pendingCommand }
                let input = try LocalStoreCodec.object(command.input,keys:["compatibility","parameters"])
                guard input["compatibility"] == self.binding.json else { throw LocalControllerFailure.incompatiblePending }
                let parameters = input["parameters"]!, action = try LocalGameAction.decode(command.action,parameters)
                let source = command.source == nil ? nil : capture.currentRecord
                let computed = try LocalContinuationRules.compute(action:action,source:source,careerID:command.careerID,parameters:parameters,factory:LocalWorldFactory(bundle:self.bundle),catalogue:self.catalogue)
                if let staged = capture.stagedRecord { guard staged == computed else { throw LocalControllerFailure.malformedRecord } }
                prepared = try self.store.preflightRecovery(capture:capture,result:computed)
            } catch { return .recoveryUnavailable(self.recoveryCode(error)) }
            do {
                let attempt = LocalUncertainAttempt.mutation(source:prepared.proofSource,command:prepared.command,result:prepared.result,reference:try prepared.expectedReference())
                let lease = try self.context.admit(origin,steps:["stage","finish"])
                do {
                    try self.store.stagePrepared(prepared,authorize:{try lease.consume("stage")})
                    _ = try self.store.finish(prepared.command,authorize:{try lease.consume("finish")})
                } catch { self.uncertain = attempt; return .outcomeUnknown }
                self.uncertain = nil
                return self.deliver(origin,library:false,knownCommit:true)
            } catch { return self.errorBeforeAcceptance(error) }
        }
    }
    /// Only explicit Load can debit. Reconciliation/resume never takes an arbitrary career handle.
    public func load(careerID:String,expectedAccountRevision:Int64,origin:LocalOrigin) async -> LocalControllerReply {
        await run(origin) {
            guard !self.hasUncertainty else { return .outcomeUnknown }
            do {
                try self.context.check(origin)
                let capture = try self.store.captureCurrent(expectedAccountRevision:expectedAccountRevision)
                guard capture.account.pending == nil else { throw LocalStoreFailure.pendingCommand }
                guard let target = capture.account.careers.first(where:{$0.careerID == careerID}) else { throw LocalStoreFailure.unknownCareer }
                guard capture.account.balance > 0 else { throw LocalStoreFailure.insufficientCredits }
                let prepared = try self.store.preflightLoad(capture:capture,careerID:careerID)
                let attempt = LocalUncertainAttempt.load(source:capture,target:target)
                let lease = try self.context.admit(origin,steps:["load"])
                do { _ = try self.store.loadPrepared(prepared,authorize:{try lease.consume("load")}) }
                catch { self.uncertain = attempt; return .outcomeUnknown }
                return self.deliver(origin,library:false,knownCommit:true)
            } catch { return self.errorBeforeAcceptance(error) }
        }
    }
    public func teamAdvice(careerID:String,expectedAccountRevision:Int64,formation:String,origin:LocalOrigin) async -> LocalControllerReply {
        await run(origin) {
            guard !self.hasUncertainty else { return .outcomeUnknown }
            do {
                let capture = try self.store.readForAction(careerID:careerID,expectedAccountRevision:expectedAccountRevision)
                guard var world = capture.currentRecord?.world, let human = world.state["human_club_key"]?.integer else { throw LocalControllerFailure.invalidInput }
                guard let record = capture.currentRecord else { throw LocalControllerFailure.malformedRecord }
                try LocalContinuationRules.validate(record)
                guard record.continuation == .office, try !LocalContinuationRules.requiresChoices(world), (world.state["calendar"]?["friendly_results"]?.array?.count ?? 4) < 4 else { throw LocalControllerFailure.unsupportedProgression }
                guard LocalMatchRules.supportedFormations.contains(formation), world.state["clubs"]?.array?[Int(human)]["default_formation"]?.string == formation else { throw LocalControllerFailure.unsupportedProgression }
                var selected = try LocalSeasonSelection.selection(world:&world,clubKey:Int(human)).object!
                selected["individual_tactics"] = .object([:]); selected["planned_substitutions"] = .array([])
                let selection = LocalJSONValue.object(selected)
                var fields = LocalSnapshotAssembler.common(capture,origin:origin,binding:self.binding)
                fields.removeValue(forKey:"credits"); fields.removeValue(forKey:"pendingAction")
                fields["careerID"] = .string(careerID); fields["careerBlobRevision"] = .integer(capture.currentReference!.revision); fields["selection"] = selection
                let advice = LocalJSONValue.object(fields)
                try LocalSnapshotAssembler.safe(advice); try self.store.requireCurrent(capture); try self.context.check(origin)
                return .advice(advice)
            } catch { return self.errorBeforeAcceptance(error) }
        }
    }
    func readCode(_ error:Error) -> String {
        if let error = error as? LocalStoreFailure {
            switch error {
            case .inaccessible:return "protectedDataUnavailable"
            case .claimUnavailable:return "claimUnavailable"
            case .corrupt,.unsupportedSize:return "corruptStore"
            case .uninitialized:return "uninitializedStore"
            case .busy:return "busy"
            case .staleRevision:return "staleRevision"
            case .noCurrentCareer:return "noCurrentCareer"
            default:return "projectionUnavailable"
            }
        }
        if let failure = error as? LocalLineupValidator.Failure, failure == .malformedWorld { return "corruptStore" }
        if error as? LocalContractDecisions.Failure == .invalidWorld { return "corruptStore" }
        if let failure = error as? LocalWeeklyEconomy.Failure, case .malformedWorld = failure { return "corruptStore" }
        if let failure = error as? LocalContractClock.Failure, case .malformedWorld = failure { return "corruptStore" }
        if error is LocalJSONValue.Failure { return "corruptStore" }
        if error as? LocalControllerFailure == .malformedRecord { return "corruptStore" }
        if error as? LocalControllerFailure == .incompatiblePending { return "incompatibleRecovery" }
        return "projectionUnavailable"
    }
    private func recoveryCode(_ error:Error) -> String {
        let code = readCode(error)
        return ["incompatibleRecovery","corruptStore","protectedDataUnavailable","claimUnavailable"].contains(code) ? code : "recoveryFailed"
    }
    func errorBeforeAcceptance(_ error:Error) -> LocalControllerReply {
        if let error = error as? LocalStoreFailure {
            switch error {
            case .inaccessible,.claimUnavailable,.corrupt,.uninitialized:return .readUnavailable(readCode(error))
            case .busy:return .rejectedBeforeAcceptance("busy")
            case .staleRevision:return .rejectedBeforeAcceptance("staleRevision")
            case .pendingCommand:return .rejectedBeforeAcceptance("pendingAction")
            case .insufficientCredits:return .rejectedBeforeAcceptance("insufficientCredits")
            case .unknownCareer:return .rejectedBeforeAcceptance("unknownCareer")
            case .noCurrentCareer:return .rejectedBeforeAcceptance("noCurrentCareer")
            case .unsupportedSize:return .rejectedBeforeAcceptance("unsupportedSize")
            case .invalidInput:return .rejectedBeforeAcceptance("invalidRequest")
            case .revisionExhausted:return .rejectedBeforeAcceptance("unsupportedProgression")
            case .persistenceFailed:return .readUnavailable("protectedDataUnavailable")
            }
        }
        if let error = error as? LocalControllerFailure {
            switch error {
            case .staleContext:return .staleContext
            case .busy:return .rejectedBeforeAcceptance("busy")
            case .invalidInput:return .rejectedBeforeAcceptance("invalidRequest")
            case .unsupportedProgression:return .rejectedBeforeAcceptance("unsupportedProgression")
            case .incompatiblePending:return .recoveryUnavailable("incompatibleRecovery")
            case .malformedRecord:return .readUnavailable("corruptStore")
            }
        }
        if error is LocalJSONValue.Failure { return .readUnavailable("corruptStore") }
        if error is LocalPublicViews.Failure { return .readUnavailable("projectionUnavailable") }
        if let failure = error as? LocalFirstFriendly.Failure {
            switch failure {
            case .malformedWorld,.invalidDate:return .readUnavailable("corruptStore")
            case .unsupportedCareerStage,.firstFriendlyAlreadyPlayed,.unpreparedCompetitions:return .rejectedBeforeAcceptance("unsupportedProgression")
            case .malformedSelection:return .rejectedBeforeAcceptance("invalidSelection")
            }
        }
        if let failure = error as? LocalNextFriendly.Failure {
            switch failure {
            case .unsupportedFixture:return .rejectedBeforeAcceptance("invalidRequest")
            case .unsupportedCareerStage:return .rejectedBeforeAcceptance("unsupportedProgression")
            case .malformedSelection:return .rejectedBeforeAcceptance("invalidSelection")
            case .malformedWorld,.inconsistentHistory,.unpreparedCompetitions,.invalidDate:return .readUnavailable("corruptStore")
            }
        }
        if let failure = error as? LocalWorldFactory.Failure {
            switch failure {
            case .invalidOverride,.nonPlayableManagedClub:return .rejectedBeforeAcceptance("invalidSetupOption")
            case .invalidWorld:return .readUnavailable("corruptStore")
            }
        }
        if error as? LocalAcademyDecisions.Failure == .invalidWorld || error as? LocalOfferReview.Failure == .invalidWorld { return .readUnavailable("corruptStore") }
        if let failure = error as? LocalLineupValidator.Failure {
            if failure == .malformedWorld { return .readUnavailable("corruptStore") }
            return .rejectedBeforeAcceptance("invalidSelection")
        }
        if error as? LocalContractDecisions.Failure == .invalidWorld { return .readUnavailable("corruptStore") }
        if let failure = error as? LocalWeeklyEconomy.Failure {
            if case .malformedWorld = failure { return .readUnavailable("corruptStore") }
        }
        if let failure = error as? LocalContractClock.Failure {
            if case .malformedWorld = failure { return .readUnavailable("corruptStore") }
        }
        if error as? LocalContractDecisions.Failure == .invalidTerms { return .rejectedBeforeAcceptance("invalidTerms") }
        return .rejectedBeforeAcceptance("domainRejected")
    }
}
