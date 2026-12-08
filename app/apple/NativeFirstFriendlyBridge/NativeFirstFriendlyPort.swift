import Foundation

final class NativeMatchDispatchPermit {
    private let lock = NSLock()
    private var used = false
    let intent: MatchIntent
    let revision: Int
    let context: LoadSessionContext
    init(intent: MatchIntent, revision: Int, context: LoadSessionContext) {
        self.intent = intent; self.revision = revision; self.context = context
    }
    func consume(intent: MatchIntent, revision: Int, context: LoadSessionContext) throws {
        lock.lock(); defer { lock.unlock() }
        guard !used, self.intent == intent, self.revision == revision, self.context == context else { throw CareerMatchFailure.contextChanged }
        used = true
    }
}

final class NativeFirstFriendlyPort {
    let broker: NativeSessionBroker
    let admission: NativeCommandAdmission
    init(broker: NativeSessionBroker, admission: NativeCommandAdmission) { self.broker = broker; self.admission = admission }
    func context(access: NativeLoadAccess) async throws -> LoadSessionContext {
        try access.requireValid()
        let status = await broker.status()
        guard !status.uncertainAuthentication, status.account?.id == access.accountID, status.epoch == access.epoch else { throw CareerMatchFailure.contextChanged }
        let configuration = await broker.configuration
        let scope = try JournalScope(applicationBase: configuration.applicationBase, accountID: access.accountID, allowDebugLoopbackHTTP: configuration.allowsInsecureLoopback)
        guard scope == admission.scope else { throw CareerMatchFailure.contextChanged }
        try access.requireValid()
        return try LoadSessionContext(scope:scope,epoch:status.epoch)
    }
    func require(_ expected: LoadSessionContext, access: NativeLoadAccess) async throws {
        guard try await context(access:access) == expected else { throw CareerMatchFailure.contextChanged }
    }
    private func target(_ intent: MatchIntent, context: LoadSessionContext) throws -> NativeMatchTarget {
        guard intent.scope == context.scope else { throw CareerMatchFailure.contextChanged }
        return try NativeMatchTarget(careerID:intent.careerID,operationID:intent.operationID,accountID:context.scope.accountID,epoch:context.epoch)
    }
    func dispatch(_ created: MatchJournalSnapshot, context expected: LoadSessionContext, access: NativeLoadAccess) async throws -> NativeOriginalMatch {
        guard !created.acknowledged else { throw CareerMatchFailure.unresolved }
        try await require(expected,access:access)
        let intent = created.intent
        let permit = NativeMatchDispatchPermit(intent:intent,revision:created.revision,context:expected)
        let reply = try await broker.performNativeFirstFriendly(target(intent,context:expected),submission:intent.submissionJSON) { [self] in
            try admission.authorizeMatchDispatch(intent:intent,revision:created.revision) {
                try Task.checkCancellation(); try access.requireValid()
                try permit.consume(intent:intent,revision:created.revision,context:expected)
            }
        }
        try await require(expected,access:access)
        guard reply.epoch == expected.epoch, reply.status == 200 else { throw CareerMatchFailure.unavailable }
        return try NativeOriginalMatch(envelope:reply.body,intent:intent)
    }
    func receipt(_ intent: MatchIntent, context expected: LoadSessionContext, access: NativeLoadAccess) async throws -> MatchReceipt {
        try await require(expected,access:access)
        let reply = try await broker.readNativeFirstFriendly(target(intent,context:expected),kind:.receipt)
        try await require(expected,access:access)
        guard reply.status == 200,reply.epoch == expected.epoch,reply.body.count <= 65536,
              let data = try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw CareerMatchFailure.unavailable }
        return try MatchReceipt(data:JSONSerialization.data(withJSONObject:data,options:[.sortedKeys]),matching:intent)
    }
    func summary(_ intent: MatchIntent, receipt: MatchReceipt, context expected: LoadSessionContext, access: NativeLoadAccess) async throws -> NativeMatchSummary {
        try await require(expected,access:access)
        let reply = try await broker.readNativeFirstFriendly(target(intent,context:expected),kind:.summary)
        try await require(expected,access:access)
        guard reply.status == 200,reply.epoch == expected.epoch else { throw CareerMatchFailure.unavailable }
        return try NativeMatchSummary(envelope:reply.body,intent:intent,receipt:receipt)
    }
    func careerVersion(careerID: Int, context expected: LoadSessionContext, access: NativeLoadAccess) async throws -> Int {
        try await require(expected,access:access)
        let reply = try await broker.perform(.read(path:"/careers/\(careerID)",accountID:expected.scope.accountID,epoch:expected.epoch))
        try await require(expected,access:access)
        guard reply.status == 200,reply.epoch == expected.epoch,
              let data = try MatchJSON.parse(reply.body)["data"] as? [String:Any],data["state"] is [String:Any],
              let career = data["career"] as? [String:Any],try MatchJSON.integer(career["id"],min:1) == careerID else { throw CareerMatchFailure.unavailable }
        return try MatchJSON.integer(career["version"],min:1)
    }
    func requireNextQueues(careerID:Int,version:Int,context:LoadSessionContext,access:NativeLoadAccess,targetFixtureIndex:Int = -3)async throws {
        try await require(context,access:access)
        let sources=try admission.nextMatchSources(careerID:careerID,expectedVersion:version,targetFixtureIndex:targetFixtureIndex)
        let effects=try sources.map { guard let effect=$0.receipt.effect else { throw CareerMatchFailure.unresolved };return effect }
        let reply=try await broker.perform(.read(path:"/careers/\(careerID)",accountID:context.scope.accountID,epoch:context.epoch))
        try await require(context,access:access)
        guard reply.status==200,reply.epoch==context.epoch,let data=try MatchJSON.parse(reply.body)["data"] as? [String:Any] else { throw CareerMatchFailure.unavailable }
        try NativeNextFriendlyPreflight.require(data,careerID:careerID,version:version,sources:effects,targetFixtureIndex:targetFixtureIndex)
        guard try admission.nextMatchSources(careerID:careerID,expectedVersion:version,targetFixtureIndex:targetFixtureIndex)==sources else { throw CareerMatchFailure.contextChanged }
    }
}
