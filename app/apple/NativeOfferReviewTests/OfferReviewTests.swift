import Foundation
import Darwin

private var checks=0
private enum Failure:Error { case check(String) }
private func check(_ value:Bool,_ label:String)throws { checks+=1;if !value { throw Failure.check(label) } }
private func rejects(_ label:String,_ action:()throws->Void)throws { do { try action() } catch { checks+=1;return };throw Failure.check("accepted "+label) }
private func bytes(_ value:Any)throws->Data { try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) }
private let scope=try! JournalScope(applicationBase:URL(string:"https://fixture.invalid/Game/")!,accountID:1)
private func input(_ key:String="01234567-89ab-4cde-8fab-0123456789a0")->[String:Any] {
    ["operation_id":key,"expected_version":12,"source_match_operation_id":"01234567-89ab-4cde-8fab-0123456789ad","weekly_operation_id":"01234567-89ab-4cde-8fab-0123456789ae","offer_keys":["market-3-0","market-3-12"]]
}
// Synthetic parser witnesses/results only, not actual flag mutation or backend outcomes.
private func witness(_ keys:[String])->[String:Any] {
    ["pending_offer_count":keys.count+1,"offers":keys.enumerated().map { ["offer_key":$0.element,"selection_key":$0.offset,"club_name":"Buyer \($0.offset)","amount_minor_units":100+$0.offset] as [String:Any] }]
}
private func make(_ body:[String:Any]=input())throws->OfferReviewIntent { try OfferReviewIntent(scope:scope,careerID:7,input:body,witness:witness(body["offer_keys"] as! [String])) }
private func receipt(_ intent:OfferReviewIntent)->[String:Any] {
    ["schema_version":1,"family":"career-offer-review","account_id":intent.scope.accountID,"career_id":intent.careerID,"operation_id":intent.operationID,"intent_sha256":intent.digest,"expected_version":intent.expectedVersion,"result_version":intent.expectedVersion+1,"status":"completed","completed_at":"2026-12-08T12:00:00.000001Z","effect":["source_match_operation_id":intent.sourceMatchOperationID,"weekly_operation_id":intent.weeklyOperationID,"offer_keys":intent.offerKeys,"pending_offer_count":intent.pendingOfferCount,"unreviewed_pending_offer_count":0,"reviewed_offers":intent.descriptors.map { ["offer_key":$0.offerKey,"selection_key":$0.selectionKey,"club_name":$0.clubName,"amount_minor_units":$0.amountMinorUnits,"status":"pending","reviewed":true] as [String:Any] }]]
}
@main private struct OfferReviewTests {
    static func main()throws {
        if CommandLine.arguments.count>1,CommandLine.arguments[1]=="--kill" {
            let root=URL(fileURLWithPath:CommandLine.arguments[2]),boundary=CommandLine.arguments[3],intent=try make(),journal=try OfferReviewJournal(root:root,scope:scope)
            try journal.begin(intent)
            if boundary != "prepared" {
                let lookup=try journal.beginObservation(),observation=try journal.observe(lookup,receiptData:bytes(receipt(intent)))
                if boundary=="acked" { try journal.acknowledge(observation) }
            };kill(getpid(),SIGKILL);throw Failure.check("kill failed")
        }
        let apple=URL(fileURLWithPath:CommandLine.arguments[1]),vectors=try MatchJSON.parse(Data(contentsOf:apple.appendingPathComponent("NativeOfferReviewTests/offer-review-intent-vectors.json")))
        for row in vectors["vectors"] as! [[String:Any]] {
            let body=row["input"] as! [String:Any],intent=try OfferReviewIntent(scope:scope,careerID:7,input:body,witness:witness(body["offer_keys"] as! [String]))
            try check(intent.digest==row["intent_sha256"] as? String,"shared nine-item intent digest")
            try check(intent.preimage==row["preimage"] as? String,"shared exact key/case/order bytes")
        }
        let intent=try make(),valid=receipt(intent)
        let parsed=try OfferReviewReceipt(data:bytes(valid),matching:intent)
        try check(parsed.completed && parsed.effect?.reviewedOffers==intent.descriptors,"strict synthetic descriptors and counts")
        for label in ["empty","eleven","duplicate","case-extra","bad-key","bool-version","float-version","extra"] {
            var body=input()
            switch label {
            case "empty":body["offer_keys"]=[]
            case "eleven":body["offer_keys"]=(0..<11).map {"offer-\($0)"}
            case "duplicate":body["offer_keys"]=["same","same"]
            case "case-extra":body["Operation_id"]=body["operation_id"]
            case "bad-key":body["offer_keys"]=["space key"]
            case "bool-version":body["expected_version"]=true
            case "float-version":body["expected_version"]=1.5
            default:body["url"]="https://fixture.invalid"
            }
            try rejects("invalid intent "+label) { _=try make(body) }
        }
        for label in ["order","count","missing","buyer-size","price-bool"] {
            var capture=witness(intent.offerKeys),rows=capture["offers"] as! [[String:Any]]
            switch label {
            case "order":rows.reverse()
            case "count":capture["pending_offer_count"]=1
            case "missing":rows.removeLast()
            case "buyer-size":rows[0]["club_name"]=String(repeating:"x",count:4097)
            default:rows[0]["amount_minor_units"]=true
            };capture["offers"]=rows
            try rejects("invalid captured witness "+label) { _=try OfferReviewIntent(scope:scope,careerID:7,input:input(),witness:capture) }
        }
        for label in ["source","weekly","keys","order","buyer","player","price","reviewed-zero","reviewed-false","status","count","unreviewed","extra"] {
            var value=valid,effect=value["effect"] as! [String:Any],rows=effect["reviewed_offers"] as! [[String:Any]]
            switch label {
            case "source":effect["source_match_operation_id"]="00000000-0000-4000-8000-000000000001"
            case "weekly":effect["weekly_operation_id"]="00000000-0000-4000-8000-000000000001"
            case "keys":effect["offer_keys"]=intent.offerKeys.reversed().map {$0}
            case "order":rows.reverse()
            case "buyer":rows[0]["club_name"]="Another buyer"
            case "player":rows[0]["selection_key"]=99
            case "price":rows[0]["amount_minor_units"]=101
            case "reviewed-zero":rows[0]["reviewed"]=0
            case "reviewed-false":rows[0]["reviewed"]=false
            case "status":rows[0]["status"]="accepted"
            case "count":effect["pending_offer_count"]=0
            case "unreviewed":effect["unreviewed_pending_offer_count"]=1
            default:effect["cash"]=0
            };effect["reviewed_offers"]=rows;value["effect"]=effect
            try rejects("invalid effect "+label) { _=try OfferReviewReceipt(data:bytes(value),matching:intent) }
        }
        for field in ["account_id","career_id","expected_version","result_version"] {
            var value=valid;value[field]=true;try rejects("receipt bool integer "+field) { _=try OfferReviewReceipt(data:bytes(value),matching:intent) }
        }
        let text=String(data:try bytes(valid),encoding:.utf8)!
        for raw in ["{\"schema\\u005fversion\":1,"+text.dropFirst(),text.replacingOccurrences(of:"\"expected_version\":12",with:"\"expected_version\":12e0"),text.replacingOccurrences(of:"\"account_id\":1",with:"\"account_id\":1.0")] {
            try rejects("duplicate or nonliteral integer raw JSON") { _=try OfferReviewReceipt(data:Data(raw.utf8),matching:intent) }
        }
        var negative=valid;negative["status"]="not_observed";for field in ["intent_sha256","expected_version","result_version","effect","completed_at"] { negative[field]=NSNull() }
        try check(try !OfferReviewReceipt(data:bytes(negative),matching:intent).completed,"absence nonterminal")
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer { try? FileManager.default.removeItem(at:root) }
        let journal=try OfferReviewJournal(root:root.appendingPathComponent("normal"),scope:scope);try journal.begin(intent)
        try check(try journal.snapshot()?.intent==intent,"exact descriptor witness durable before any dispatch")
        try rejects("pending never rekeys") { try journal.begin(make(input("00000000-0000-4000-8000-000000000002"))) }
        let first=try journal.beginObservation(),observation=try journal.observe(first,receiptData:bytes(valid))
        let other=try OfferReviewJournal(root:root.appendingPathComponent("normal"),scope:scope),newer=try other.beginObservation()
        try rejects("failed newer receipt invalidates old positive") { _=try other.observe(newer,receiptData:nil) }
        try rejects("old observer cannot acknowledge") { try journal.acknowledge(observation) }
        try rejects("late old callback cannot replace newer generation") { _=try journal.observe(first,receiptData:bytes(valid)) }
        let latest=try other.beginObservation(),ready=try other.observe(latest,receiptData:bytes(valid))
        let before=try other.snapshot();try rejects("synchronous current-authority fence rejects without acknowledgement") { try other.acknowledge(ready) { throw Failure.check("fence") } }
        try check(try other.snapshot()==before,"failed fence preserves original record")
        try other.acknowledge(ready);try check(try other.snapshot()?.acknowledged==true,"explicit latest receipt acknowledgement persisted")
        let file=root.appendingPathComponent("normal/offer-review-v1-"+scope.storageKey+".json"),saved=try Data(contentsOf:file)
        try Data("torn".utf8).write(to:file)
        try rejects("torn journal fails closed") { _=try OfferReviewJournal(root:root.appendingPathComponent("normal"),scope:scope) }
        try saved.write(to:file)
        for literal in ["1.0","1e0"] {
            var envelope=try MatchJSON.parse(saved)
            let payload=Data(base64Encoded:envelope["payload"] as! String)!,text=String(data:payload,encoding:.utf8)!
            let changed=Data(text.replacingOccurrences(of:"\"accountID\":1",with:"\"accountID\":"+literal).utf8)
            envelope["payload"]=changed.base64EncodedString();envelope["checksum"]=journalSHA256(changed);try bytes(envelope).write(to:file)
            try rejects("strict persisted scope integer "+literal) { _=try OfferReviewJournal(root:root.appendingPathComponent("normal"),scope:scope) }
            try saved.write(to:file)
        }
        for boundary in ["prepared","observed","acked"] {
            let directory=root.appendingPathComponent(boundary),process=Process();process.executableURL=URL(fileURLWithPath:CommandLine.arguments[0]);process.arguments=["--kill",directory.path,boundary];process.standardOutput=Pipe();process.standardError=Pipe();try process.run();process.waitUntilExit()
            try check(process.terminationReason == .uncaughtSignal && process.terminationStatus==SIGKILL,"real SIGKILL "+boundary)
            let restored=try OfferReviewJournal(root:directory,scope:scope),snapshot=try restored.snapshot()
            try check(snapshot?.intent==intent && snapshot?.acknowledged==(boundary=="acked"),"fresh instance retains exact outcome state "+boundary)
            if boundary != "acked" {
                try rejects("no startup acknowledgement/rekey "+boundary) { try restored.begin(intent) }
                let lookup=try restored.beginObservation(),found=try restored.observe(lookup,receiptData:bytes(valid));try restored.acknowledge(found)
                try check(try restored.snapshot()?.acknowledged==true,"fresh explicit latest receipt needed "+boundary)
            }
        }
        print("Native offer-review core: \(checks) checks PASS; synthetic parser witnesses, actual temporary files/SIGKILL; no admission/network/UI authority")
    }
}
