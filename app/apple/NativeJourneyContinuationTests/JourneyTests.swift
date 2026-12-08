import Foundation
import Darwin

@main struct JourneyTests {
    static var checks = 0
    static let scope = try! JournalScope(applicationBase:URL(string:"https://example.test/")!,accountID:1)
    static let key = "01234567-89ab-4cde-8fab-0123456789ab"
    static func check(_ value:Bool,_ label:String) { checks += 1; precondition(value,label) }
    static func rejects(_ label:String,_ action:()throws->Void) { checks += 1; do { try action(); fatalError(label) } catch {} }
    static func intent(_ career:Int,key:String = key) throws -> MatchIntent {
        try MatchIntent(scope:scope,careerID:career,input:["operation_id":key,"expected_version":3,"fixture_index":-4,"playback_mode":"full",
            "starting":Array(0...10),"bench":[11,12],"formation":"4-4-2-standard","tactics":[:],"individual_tactics":[:]])
    }
    static func receipt(_ intent:MatchIntent,effect:[String:Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject:["schema_version":1,"family":"career-match","account_id":1,"career_id":intent.careerID,
            "operation_id":intent.operationID,"intent_sha256":intent.digest,"expected_version":3,"result_version":4,"status":"completed","effect":effect,"completed_at":"2026-12-08T12:00:00.000001Z"],options:[.sortedKeys])
    }
    static func main() throws {
        let fixtures = URL(fileURLWithPath:CommandLine.arguments.last!)
        let vectors = try JSONSerialization.jsonObject(with:Data(contentsOf:fixtures)) as! [String:Any]
        let effect = (vectors["cases"] as! [[String:Any]])[0]["effect"] as! [String:Any]
        if CommandLine.arguments.count > 2,CommandLine.arguments[1] == "--child" {
            let root = URL(fileURLWithPath:CommandLine.arguments[2]); let boundary = CommandLine.arguments[3]
            let admission = try NativeCommandAdmission(directory:root,scope:scope);let original = try intent(7)
            _ = try admission.beginMatch(original);let lookup = try admission.beginMatchObservation()
            let observation = try admission.observeMatch(lookup,data:receipt(original,effect:effect))
            if boundary == "stage" {
                var calls = 0
                try admission.acknowledgeMatch(observation) { calls += 1; if calls == 2 { kill(getpid(),SIGKILL) } }
            } else if boundary == "ack" {
                // The actual store + MatchJournal operations in the production write ordering, stopped before witness.
                let journal = try MatchJournal(root:root,scope:scope)
                let localLookup = try journal.beginObservation()
                let local = try journal.observe(localLookup,receiptData:receipt(original,effect:effect))
                let source = try NativeJourneyContinuation(directory:root,scope:scope,careerID:7)
                try journal.acknowledge(local) { try source.stage(intent:original,observation:local) }
                kill(getpid(),SIGKILL)
            } else {
                try admission.acknowledgeMatch(observation) {}
                kill(getpid(),SIGKILL)
            }
            fatalError("child did not stop")
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let admission = try NativeCommandAdmission(directory:root.appendingPathComponent("careers"),scope:scope)
        func acknowledge(_ career:Int) throws -> MatchIntent {
            let original = try intent(career,key:career == 7 ? key:"01234567-89ab-4cde-8fab-0123456789ac")
            _ = try admission.beginMatch(original);let lookup = try admission.beginMatchObservation()
            let candidate = try admission.observeMatch(lookup,data:receipt(original,effect:effect))
            try admission.acknowledgeMatch(candidate) {};return original
        }
        let a = try acknowledge(7)
        let first = try admission.journeySource(careerID:7)!
        check(first.intent == a && first.phase == .due && first.acknowledgementRevision == first.expectedAcknowledgementRevision,"exact per-career original intent and witness retained")
        check(first.receipt.completed && first.receipt.effect?.reportIdentitySHA256 == effect["report_identity_sha256"] as? String,"immutable completed report identity retained")
        let b = try acknowledge(8)
        check(try admission.matchSnapshot()?.intent == b,"account match journal now belongs to B")
        check(try admission.journeySource(careerID:7) == first,"return to A retains exact source after B overwrites account match")
        check(try admission.journeySource(careerID:8)?.intent == b,"B has independent retained source")
        rejects("same-career due source cannot be overwritten") { _ = try admission.beginMatch(intent(7,key:"01234567-89ab-4cde-8fab-0123456789ad")) }
        let otherScope = try JournalScope(applicationBase:URL(string:"https://example.test/")!,accountID:2)
        let other = try NativeCommandAdmission(directory:root.appendingPathComponent("careers"),scope:otherScope)
        check(try other.journeySource(careerID:7) == nil,"other account cannot inherit source")

        let failedRoot = root.appendingPathComponent("failed-ack")
        let failed = try NativeCommandAdmission(directory:failedRoot,scope:scope);let original = try intent(7)
        _ = try failed.beginMatch(original);let lookup = try failed.beginMatchObservation()
        let observation = try failed.observeMatch(lookup,data:receipt(original,effect:effect))
        var fences = 0
        rejects("view revoked after staged write prevents ack") {
            try failed.acknowledgeMatch(observation) { fences += 1; if fences == 2 { throw JournalFailure.staleReceipt } }
        }
        check(try failed.journeySource(careerID:7)?.phase == .staged,"failed acknowledgement retains staged binding")
        check(try failed.matchSnapshot()?.acknowledged == false,"staged binding never claims match acknowledged")
        rejects("pending match prevents source substitution") { _ = try failed.beginMatch(intent(8)) }
        let latest = try failed.beginMatchObservation()
        let fresh = try failed.observeMatch(latest,data:receipt(original,effect:effect))
        try failed.acknowledgeMatch(fresh) {}
        check(try failed.journeySource(careerID:7)?.phase == .due,"explicit latest receipt can finish original staged source")

        for boundary in ["stage","ack","witness"] {
            let at = root.appendingPathComponent(boundary)
            let child = Process();child.executableURL = URL(fileURLWithPath:CommandLine.arguments[0]);child.arguments = ["--child",at.path,boundary,fixtures.path]
            child.standardOutput = Pipe();child.standardError = Pipe();try child.run();child.waitUntilExit()
            check(child.terminationReason == .uncaughtSignal && child.terminationStatus == SIGKILL,"real child killed at \(boundary) boundary")
            let restored = try NativeCommandAdmission(directory:at,scope:scope)
            let source = try restored.journeySource(careerID:7)!
            if boundary == "stage" {
                check(source.phase == .staged && source.acknowledgementRevision == nil,"crash before ack cannot publish due")
                check(try restored.matchSnapshot()?.acknowledged == false,"original match stays unresolved")
                rejects("staged crash cannot overwrite match") { _ = try restored.beginMatch(intent(8)) }
            } else {
                check(source.phase == .due && source.acknowledgementRevision != nil,"exact durable ack repairs or retains due witness")
                let repeated = try restored.journeySource(careerID:7)
                check(repeated == source,"local repair is idempotent")
                _ = try restored.beginMatch(intent(8))
                check(try restored.journeySource(careerID:7) == source,"witness persists before global overwrite")
            }
        }
        let missingRoot = root.appendingPathComponent("missing-source")
        let legacy = try MatchJournal(root:missingRoot,scope:scope);try legacy.begin(original)
        let legacyCandidate = try legacy.observe(receipt(original,effect:effect));try legacy.acknowledge(legacyCandidate)
        let missing = try NativeCommandAdmission(directory:missingRoot,scope:scope)
        rejects("legacy acknowledged journal without retained receipt cannot invent a source") { _ = try missing.beginMatch(intent(8)) }

        let corruptRoot = root.appendingPathComponent("corrupt-source")
        let corrupt = try NativeCommandAdmission(directory:corruptRoot,scope:scope)
        _ = try corrupt.beginMatch(original);let corruptLookup = try corrupt.beginMatchObservation()
        let corruptCandidate = try corrupt.observeMatch(corruptLookup,data:receipt(original,effect:effect))
        try corrupt.acknowledgeMatch(corruptCandidate) {}
        let sourceFile = corruptRoot.appendingPathComponent("journey-cycle-v1-" + scope.storageKey + "-7-" + journalSHA256(Data(original.operationID.utf8)) + ".json")
        try Data("torn".utf8).write(to:sourceFile)
        rejects("corrupt continuation cannot be used") { _ = try corrupt.journeySource(careerID:7) }
        rejects("corrupt source prevents global match overwrite") { _ = try corrupt.beginMatch(intent(8)) }
        rejects("corrupt source prevents a new load") { try corrupt.locked { try corrupt.validateNewLoad() } }

        let failRoot = root.appendingPathComponent("storage-failure")
        let storage = try NativeCommandAdmission(directory:failRoot,scope:scope)
        _ = try storage.beginMatch(original);let storageLookup = try storage.beginMatchObservation()
        let storageCandidate = try storage.observeMatch(storageLookup,data:receipt(original,effect:effect))
        try FileManager.default.createDirectory(at:failRoot.appendingPathComponent("journey-v1-" + scope.storageKey + "-career-7.json"),withIntermediateDirectories:false)
        rejects("unusable source storage fails before match ack") { try storage.acknowledgeMatch(storageCandidate) {} }
        check(try storage.matchSnapshot()?.acknowledged == false,"source write failure leaves original match pending")

        let defaultFile = try AtomicJournalFile(root:root.appendingPathComponent("sizes"),key:"default")
        rejects("default journal limit remains8KiB") { try defaultFile.replace(Data(repeating:1,count:8193)) }
        let bounded = try AtomicJournalFile(root:root.appendingPathComponent("sizes"),key:"continuation",maximumBytes:256 * 1024)
        try bounded.replace(Data(repeating:1,count:8193))
        check(try bounded.read()?.count == 8193,"only explicit per-file budget grows")
        rejects("continuation budget enforced") { try bounded.replace(Data(repeating:1,count:256 * 1024 + 1)) }
        print("Native journey continuation: \(checks) checks PASS; real files and SIGKILL, no HTTP or physical power-loss proof")
    }
}
