import Foundation
import Darwin

private var fixture:[String:Any]=[:]
private var checks=0
private enum Failure:Error { case check(String) }
private func check(_ value:Bool,_ label:String)throws { checks+=1;if !value { throw Failure.check(label) } }
private func rejects(_ label:String,_ body:()throws->Void)throws {
    do { try body() } catch { checks+=1;return };throw Failure.check("accepted "+label)
}
private var account:Int { fixture["account_id"] as! Int }
private var career:Int { fixture["career_id"] as! Int }
private var scope:JournalScope { try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account) }
private var originalReceipt:[String:Any] { fixture["match_receipt"] as! [String:Any] }
private var stages:[String:[String:Any]] { fixture["stages"] as! [String:[String:Any]] }
private let upper="ABCDEF00-0000-0000-0000-000000000019"
private let lower="abcdef00-0000-0000-0000-000000000019"
private func raw(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private func intent(_ operation:String?=nil,version:Int?=nil)throws->MatchIntent {
    var input=fixture["match_input"] as! [String:Any]
    if let operation { input["operation_id"]=operation };if let version { input["expected_version"]=version }
    return try MatchIntent(scope:scope,careerID:career,input:input)
}
private func receipt(_ intent:MatchIntent)throws->Data {
    // Distinct operation/version bindings are synthetic storage fixtures, not actual next-friendly outcomes.
    var value=originalReceipt;value["operation_id"]=intent.operationID;value["intent_sha256"]=intent.digest
    value["expected_version"]=intent.expectedVersion;value["result_version"]=intent.expectedVersion+1
    return try raw(value)
}
private func seedLegacy(_ root:URL,finance:Bool=true)throws {
    // Construct the actual pre-C2 file layout without invoking automatic cycle migration.
    let original=try intent(),match=try MatchJournal(root:root,scope:scope)
    let source=try NativeJourneyContinuation(directory:root,scope:scope,careerID:career)
    try match.begin(original);let lookup=try match.beginObservation(),observation=try match.observe(lookup,receiptData:raw(originalReceipt))
    try match.acknowledge(observation) { try source.stage(intent:original,observation:observation) };_=try source.witness(match.snapshot()!)
    if finance {
        let r=stages["4"]!["receipt"] as! [String:Any]
        let weekly=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:original.operationID,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
        let journal=try WeeklyJournal(root:root,scope:scope),store=try NativeWeeklyContinuation(directory:root,scope:scope,careerID:career)
        try journal.begin(weekly);let l=try journal.beginObservation(),o=try journal.observe(l,receiptData:raw(r))
        try journal.acknowledge(o) { try store.stage(intent:weekly,observation:o) };_=try source.settle(store.witness(journal.snapshot()!))
        for n in 5...7 {
            let row=stages[String(n)]!;let decision=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:original.operationID,input:row["command"] as! [String:Any])
            let journal=try DecisionJournal(root:root,scope:scope),store=try NativeDecisionContinuation(directory:root,scope:scope,careerID:career)
            try journal.begin(decision);let l=try journal.beginObservation(),o=try journal.observe(l,receiptData:raw(row["receipt"]!))
            try journal.acknowledge(o) { try store.stage(intent:decision,observation:o) };_=try store.publish(store.witness(journal.snapshot()!))
        }
    }
}
private func retainedBytes(_ root:URL)throws->[String:Data] {
    var result:[String:Data]=[:]
    let prefixes=["journey-v1-","weekly-result-v1-","decision-result-v1-","decision-latest-v1-","journey-cycle-v1-","weekly-cycle-v1-"]
    for file in try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
        where file.pathExtension=="json" && prefixes.contains(where:{file.lastPathComponent.hasPrefix($0)}) {
        result[file.lastPathComponent]=try Data(contentsOf:file)
    };return result
}
private func verify(_ expected:[String:Data],_ root:URL)throws {
    for(name,data) in expected { try check(try Data(contentsOf:root.appendingPathComponent(name))==data,"old source/receipt/witness unchanged "+name) }
}
private func prepare(_ root:URL,operation:String,expected:NativeCareerCyclePointer,stop:String?=nil)throws {
    let cycles=try NativeCareerCycle(directory:root,scope:scope,careerID:career)
    let journal=try MatchJournal(root:root,scope:scope);let next=try intent(operation,version:7)
    try journal.begin(next);let lookup=try journal.beginObservation();let observed=try journal.observe(lookup,receiptData:receipt(next))
    try journal.acknowledge(observed) {
        try cycles.stage(intent:next,observation:observed,expectedPredecessor:expected)
        if stop=="stage" { kill(getpid(),SIGKILL) }
    }
    if stop=="ack" { kill(getpid(),SIGKILL) }
    _=try cycles.witness(journal.snapshot()!)
    if stop=="witness" { kill(getpid(),SIGKILL) }
    if stop=="pre-pointer" { _=try cycles.retainedMatch(operationID:operation);kill(getpid(),SIGKILL) }
    if stop=="post-pointer" { _=try cycles.publish(operationID:operation);kill(getpid(),SIGKILL) }
}
@main struct CycleTests {
    static func main()throws {
        fixture=try MatchJSON.parse(Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments.last!)))
        if CommandLine.arguments.count>2,CommandLine.arguments[1]=="--publish" {
            do {
                let cycles=try NativeCareerCycle(directory:URL(fileURLWithPath:CommandLine.arguments[2]),scope:scope,careerID:career)
                _=try cycles.publish(operationID:CommandLine.arguments[3]);exit(0)
            } catch JournalFailure.staleReceipt { exit(3) } catch JournalFailure.busy { exit(2) }
        }
        if CommandLine.arguments.count>2,CommandLine.arguments[1]=="--crash" {
            let root=URL(fileURLWithPath:CommandLine.arguments[2]);let cycles=try NativeCareerCycle(directory:root,scope:scope,careerID:career)
            try prepare(root,operation:upper,expected:cycles.active()!,stop:CommandLine.arguments[3]);fatalError("child did not die")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let migrated=root.appendingPathComponent("migration");try seedLegacy(migrated)
        let legacy=try retainedBytes(migrated);let cycles=try NativeCareerCycle(directory:migrated,scope:scope,careerID:career)
        let first=try cycles.importLegacy()!
        try check(first.identity.sourceOperationID==originalReceipt["operation_id"] as? String && first.identity.resultVersion==3,"witnessed original cycle imported")
        try verify(legacy,migrated);try check(try cycles.importLegacy()==first,"migration idempotent")
        let source=try cycles.retainedMatch(operationID:first.identity.sourceOperationID)!
        let finance=try cycles.retainedWeekly(sourceMatchOperationID:first.identity.sourceOperationID)!
        let decision=try NativeCommandAdmission(directory:migrated,scope:scope).decisionSource(careerID:career)!
        try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:first,match:source,weekly:finance,decision:decision,pending:[]) == .decision(7),"current first financial closure7 remains active")
        for family in [NativeCycleFamily.load,.match,.weekly,.decision] {
            try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:first,match:source,weekly:finance,decision:decision,
                pending:[NativeCyclePending(scope:scope,family:family,careerID:career)]) == .recover(family),"any pending family beats historical completion")
        }
        try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:first,match:source,weekly:finance,decision:decision,
            pending:[NativeCyclePending(scope:scope,family:.match,careerID:career+1)]) == .blockedOtherCareer(.match,career+1),"foreign pending career explicit, not fabricated")
        try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:first,match:source,weekly:finance,decision:decision,
            pending:[NativeCyclePending(scope:scope,family:.match,careerID:career),NativeCyclePending(scope:scope,family:.weekly,careerID:career)]) == .unavailable,"conflicting pending state fails closed")

        let mutable=root.appendingPathComponent("mutable");try seedLegacy(mutable,finance:false)
        let stable=try NativeCareerCycle(directory:mutable,scope:scope,careerID:career);let before=try stable.importLegacy()!
        let pointerURL=mutable.appendingPathComponent("career-cycle-v1-"+scope.storageKey+"-\(career).json");let pointerBytes=try Data(contentsOf:pointerURL)
        let r=stages["4"]!["receipt"] as! [String:Any]
        let wi=try WeeklyIntent(scope:scope,careerID:career,sourceMatchOperationID:before.identity.sourceOperationID,input:["operation_id":r["operation_id"]!,"expected_version":r["expected_version"]!])
        let wj=try WeeklyJournal(root:mutable,scope:scope);try wj.begin(wi);let wl=try wj.beginObservation();let wo=try wj.observe(wl,receiptData:raw(r))
        let ws=try NativeWeeklyContinuation(directory:mutable,scope:scope,careerID:career,retainedSourceMatchOperationID:wi.sourceMatchOperationID)
        try wj.acknowledge(wo) { try ws.stage(intent:wi,observation:wo) };let witness=try ws.witness(wj.snapshot()!)
        _=try NativeJourneyContinuation(directory:mutable,scope:scope,careerID:career,retainedOperationID:before.identity.sourceOperationID).settle(witness)
        try check(try stable.active()==before && Data(contentsOf:pointerURL)==pointerBytes,"due to settled changes record checksum without invalidating or rewriting pointer")

        let pendingRoot=root.appendingPathComponent("failed-ack")
        let pj=try MatchJournal(root:pendingRoot,scope:scope);let original=try intent();try pj.begin(original)
        let pl=try pj.beginObservation();let po=try pj.observe(pl,receiptData:raw(originalReceipt))
        let old=try NativeJourneyContinuation(directory:pendingRoot,scope:scope,careerID:career);try old.stage(intent:original,observation:po)
        let oldBytes=try retainedBytes(pendingRoot);let pending=try NativeCareerCycle(directory:pendingRoot,scope:scope,careerID:career)
        try check(try pending.importLegacy()==nil && pending.active()==nil,"staged legacy has no invented acknowledgement")
        try rejects("false actual ack cannot witness") { _=try pending.witness(pj.snapshot()!) };try verify(oldBytes,pendingRoot)
        try rejects("forged acknowledgement value is not a durable journal witness") {
            let current=try pj.snapshot()!
            _=try pending.witness(MatchJournalSnapshot(intent:current.intent,revision:current.revision+1,acknowledged:true))
        }
        try pj.acknowledge(po);let imported=try pending.importLegacy()!
        try check(imported.identity.acknowledgementRevision==pj.snapshot()!.revision,"existing actual ack repairs copy only")
        try verify(oldBytes,pendingRoot)

        let racing=root.appendingPathComponent("cas");try seedLegacy(racing)
        let race=try NativeCareerCycle(directory:racing,scope:scope,careerID:career);let predecessor=try race.importLegacy()!
        let preserved=try retainedBytes(racing)
        try prepare(racing,operation:upper,expected:predecessor);try prepare(racing,operation:lower,expected:predecessor)
        try check(try race.retainedMatch(operationID:upper)?.intent.operationID==upper && race.retainedMatch(operationID:lower)?.intent.operationID==lower,"exact UUID case has distinct retained files")
        func child(_ mode:String,_ directory:URL,_ value:String)throws->Process {
            let p=Process();p.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);p.arguments=[mode,directory.path,value,CommandLine.arguments.last!]
            p.standardOutput=Pipe();p.standardError=Pipe();try p.run();return p
        }
        let a=try child("--publish",racing,upper),b=try child("--publish",racing,lower);a.waitUntilExit();b.waitUntilExit()
        try check([a.terminationStatus,b.terminationStatus].filter{$0==0}.count==1,"two real processes produce one CAS winner")
        let winner=try race.active()!;let loser=winner.identity.sourceOperationID==upper ? lower:upper
        let stale=try child("--publish",racing,loser);stale.waitUntilExit()
        try check(stale.terminationStatus==3,"loser subsequently proves stale predecessor, not only lock contention")
        try check(try race.publish(operationID:winner.identity.sourceOperationID)==winner,"winning publication idempotent")
        try verify(preserved,racing)
        let current=try race.retainedMatch(operationID:winner.identity.sourceOperationID)!
        try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:winner,match:current,weekly:finance,decision:decision,pending:[]) == .match(8),"old Decision7 and weekly4 cannot mask new active match8")

        for boundary in ["stage","ack","witness","pre-pointer","post-pointer"] {
            let at=root.appendingPathComponent("crash-"+boundary);try seedLegacy(at)
            let store=try NativeCareerCycle(directory:at,scope:scope,careerID:career);let previous=try store.importLegacy()!;let saved=try retainedBytes(at)
            let p=try child("--crash",at,boundary);p.waitUntilExit()
            try check(p.terminationReason == .uncaughtSignal && p.terminationStatus==SIGKILL,"real SIGKILL "+boundary)
            if boundary != "post-pointer" { try check(try store.active()==previous,"old pointer remains until actual publication") }
            let actual=try MatchJournal(root:at,scope:scope).snapshot()!
            if boundary=="stage" {
                try rejects("no witness before real ack") { _=try store.witness(actual) }
                try rejects("no publish before real ack") { _=try store.publish(operationID:upper) }
            } else {
                _=try store.witness(actual);let repaired=try store.publish(operationID:upper)
                try check(repaired.identity.sourceOperationID==upper && repaired.revision==previous.revision+1,"exact durable ack repairs witness/pointer")
                try check(try store.publish(operationID:upper)==repaired,"repair does not advance pointer twice")
            }
            try verify(saved,at)
        }
        let other=try JournalScope(applicationBase:URL(string:"https://fixture.invalid/")!,accountID:account+1)
        try check(try NativeCareerCycleResolver.resolve(scope:scope,careerID:career,active:first,match:source,weekly:finance,decision:decision,
            pending:[NativeCyclePending(scope:other,family:.match,careerID:career)]) == .unavailable,"foreign-account pending input cannot confer recovery authority")
        try check(try NativeCareerCycle(directory:migrated,scope:other,careerID:career).active()==nil,"account scopes isolated")
        try check(try NativeCareerCycle(directory:migrated,scope:scope,careerID:career+1).active()==nil,"career scopes isolated")
        let retained=racing.appendingPathComponent("journey-cycle-v1-"+scope.storageKey+"-\(career)-"+journalSHA256(Data(winner.identity.sourceOperationID.utf8))+".json")
        let retainedOriginal=try Data(contentsOf:retained);try Data("torn".utf8).write(to:retained)
        try rejects("corrupt retained source fails active pointer closed") { _=try race.active() }
        try retainedOriginal.write(to:retained)
        let plan=racing.appendingPathComponent("cycle-plan-v1-"+scope.storageKey+"-\(career)-"+journalSHA256(Data(winner.identity.sourceOperationID.utf8))+".json")
        let planOriginal=try Data(contentsOf:plan);try Data("torn".utf8).write(to:plan)
        try rejects("corrupt publication plan cannot be republished") { _=try race.publish(operationID:winner.identity.sourceOperationID) }
        try planOriginal.write(to:plan)
        let envelope=try JSONSerialization.jsonObject(with:planOriginal) as! [String:Any]
        let payload=Data(base64Encoded:envelope["payload"] as! String)!
        for suffix in [".0","e0"] {
            var text=String(data:payload,encoding:.utf8)!
            let range=text.range(of:"\"accountID\":\(account)",options:.backwards)!
            text.replaceSubrange(range,with:"\"accountID\":\(account)"+suffix)
            let malformed=Data(text.utf8)
            try raw(["payload":malformed.base64EncodedString(),"checksum":journalSHA256(malformed)]).write(to:plan)
            try rejects("rechecksummed plan rejects noninteger account spelling "+suffix) { _=try race.publish(operationID:winner.identity.sourceOperationID) }
        }
        try planOriginal.write(to:plan)
        let corrupt=racing.appendingPathComponent("career-cycle-v1-"+scope.storageKey+"-\(career).json");try Data("torn".utf8).write(to:corrupt)
        try rejects("corrupt pointer fails closed") { _=try race.active() }
        try rejects("migration does not reset corrupt pointer") { _=try race.importLegacy() }
        print("Native career cycle C1: \(checks) checks PASS; storage-only synthetic cycles, real CAS/SIGKILL, no -3/runtime enablement")
    }
}
