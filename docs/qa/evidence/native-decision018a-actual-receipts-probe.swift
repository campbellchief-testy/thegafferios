        let actual = try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:ProcessInfo.processInfo.environment["GAFFER_QA_DECISION_RECEIPTS"]!))) as! [String:Any]
        let config = actual["fixture_config"] as! [String:Any]
        let receipts = actual["decision_receipts"] as! [[String:Any]]
        for (index,receipt) in receipts.enumerated() {
            let effect = receipt["effect"] as! [String:Any]
            var input:[String:Any] = ["operation_id":receipt["operation_id"]!,"expected_version":receipt["expected_version"]!,"weekly_operation_id":effect["weekly_operation_id"]!,"action":effect["action"]!]
            if index < 2 {
                let outcome = effect["contract_outcome"] as! [String:Any]
                input["player_key"] = effect["player_key"]!
                input["weekly_wage_minor_units"] = index == 0 ? 1 : outcome["agreed_weekly_wage_minor_units"]!
                input["years"] = 3
                input["signing_fee_minor_units"] = index == 0 ? 0 : outcome["minimum_signing_fee_minor_units"]!
            } else { input["trialist_key"] = effect["trialist_key"]! }
            let actualScope = try JournalScope(applicationBase:URL(string:config["application_base"] as! String)!,accountID:receipt["account_id"] as! Int,allowDebugLoopbackHTTP:true)
            let intent = try DecisionIntent(scope:actualScope,careerID:receipt["career_id"] as! Int,sourceMatchOperationID:effect["source_match_operation_id"] as! String,input:input)
            let decoded = try DecisionReceipt(data:json(receipt),matching:intent)
            guard decoded.completed else { fatalError("Actual FIX-J02 receipt failed strict decoder") }
        }
        print("QA actual FIX-J02 receipts: 3 strict native decodes PASS; no dispatch/ack")
