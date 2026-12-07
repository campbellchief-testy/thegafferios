import Foundation
// Reads only sanitized synthetic coordinator evidence; no HTTP or persistence operation.
@main struct ReceiptCompatibility {
 static func main() throws {
  let file=URL(fileURLWithPath:CommandLine.arguments[1])
  let root=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as! [String:Any]
  let proof=root["load_receipt_proof"] as! [String:Any]
  let base=URL(string:root["application_base"] as! String)!
  for (key,completed) in [("after_commit_receipt",true),("unlimited_receipt",true),("before_forward_receipt",false)] {
   let raw=proof[key] as! [String:Any]
   let scope=try JournalScope(applicationBase:base,accountID:(raw["account_id"] as! NSNumber).intValue,allowDebugLoopbackHTTP:true)
   let intent=try LoadIntent(scope:scope,careerID:(raw["career_id"] as! NSNumber).intValue,idempotencyKey:raw["idempotency_key"] as! String)
   let receipt=try LoadReceipt(data:JSONSerialization.data(withJSONObject:raw),matching:intent)
   guard receipt.completed==completed else { throw JournalFailure.receiptRequired }
   print("PASS actual synthetic wire receipt \(key): exact digest/fields/types/UTC/effect; completed=\(completed)")
  }
 }
}
