import Foundation

@main struct ClubChoiceTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ label: String) throws { guard try value() else { throw Failure.failed(label) }; checks += 1 }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        switch(actual,expected) {
        case(.object(let a),.object(let b)):try check(Set(a.keys)==Set(b.keys),path+" keys"); for key in b.keys.sorted(){try compare(a[key]!,b[key]!,path+"."+key)}
        case(.array(let a),.array(let b)):try check(a.count==b.count,path+" count"); for i in b.indices{try compare(a[i],b[i],path+"[\(i)]")}
        default:guard actual==expected else{throw Failure.failed(path+" expected \(expected) actual \(actual)")};checks += 1
        }
    }
    static func mutate(_ value: LocalJSONValue, _ path: ArraySlice<LocalJSONValue>, _ change: LocalJSONValue) throws -> LocalJSONValue {
        guard let first=path.first else{return change["value"]!}
        if let n=first.integer,var rows=value.array {
            guard rows.indices.contains(Int(n)) else{throw Failure.failed("mutation index")}
            if path.count==1 && change["remove"] == .bool(true){rows.remove(at:Int(n))}else{rows[Int(n)]=try mutate(rows[Int(n)],path.dropFirst(),change)};return .array(rows)
        }
        guard let key=first.string,var fields=value.object else{throw Failure.failed("mutation object")}
        if path.count==1{if change["remove"] == .bool(true){fields.removeValue(forKey:key)}else{fields[key]=change["value"]!}}
        else{guard let child=fields[key]else{throw Failure.failed("mutation path")};fields[key]=try mutate(child,path.dropFirst(),change)};return .object(fields)
    }
    static func sourceClass(_ error: Error) -> String? {
        if let e=error as? LocalContractDecisions.Failure {switch e{case .invalidTerms:return "InvalidArgumentException";case .invalidWorld:return "UnexpectedValueException";default:return "DomainException"}}
        if let e=error as? LocalAcademyDecisions.Failure {switch e{case .invalidKey:return "InvalidArgumentException";case .invalidWorld:return "UnexpectedValueException";default:return "DomainException"}}
        if let e=error as? LocalOfferReview.Failure {switch e{case .invalidKeys:return "InvalidArgumentException";case .invalidWorld:return "UnexpectedValueException";case .batchChanged:return "DomainException"}}
        return nil
    }
    static func apply(_ world: LocalWorldState,_ action: String,_ args: LocalJSONValue,_ countries: LocalCountryCatalogue) throws -> LocalWorldState {
        switch action {
        case "renew":return try LocalContractDecisions.renewExpired(world:world,playerKey:Int(args["player_key"]!.integer!),weeklyWage:Int(args["weekly_wage_minor_units"]!.integer!),years:Int(args["years"]!.integer!),signingFee:Int(args["signing_fee_minor_units"]!.integer!))
        case "release-expired-player":return try LocalContractDecisions.releaseExpired(world:world,playerKey:Int(args["player_key"]!.integer!))
        case "retain-trialist":return try LocalAcademyDecisions.continueTrial(world:world,trialistKey:args["trialist_key"]!.string!,catalogue:countries)
        case "sign-trialist":return try LocalAcademyDecisions.signYouth(world:world,trialistKey:args["trialist_key"]!.string!,catalogue:countries)
        case "release-trialist":return try LocalAcademyDecisions.releaseTrial(world:world,trialistKey:args["trialist_key"]!.string!,catalogue:countries)
        case "keep-offers-open":return try LocalOfferReview.keepOpen(world:world,offerKeys:args["offer_keys"]!.array!.map{$0.string!})
        default:throw Failure.failed("unknown explicit action")
        }
    }
    static func main(){do{try run()}catch{FileHandle.standardError.write(Data("FAIL \(error)\n".utf8));exit(1)}}
    static func run() throws {
        let data=try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        try check(GameDataBundle.hash(data)=="dab62971f071ebdb3343b2f98252ec52890151929c4b088bcd67b0744a0f46de","actual choice oracle bytes")
        let fixture=try LocalJSONValue.decode(data,maximumBytes:134_217_728),countries=try LocalCountryCatalogue(fileURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        try check(fixture["oracle"]?["commit"]?.string=="3bb0dc5576841afe3cd68cf4910514b552dc1c67","source")
        try compare(.array(countries.countries.map(\.jsonValue)),fixture["country_catalogue"]!["ordered_countries"]!,"actual country resource")
        var successes=0,rejections=0,rawMutatingErrors=0,cases=0
        for record in fixture["cases"]!.array! {
            let id=record["id"]!.string!,input=record["input"]!,context=fixture["contexts"]![input["context_id"]!.string!]!
            try check(GameDataBundle.hash(context["world"]!.encoded())==context["canonical_sha256"]!.string!,"context binding")
            var state=context["world"]!
            for change in input["declared_mutations"]!.array!{state=try mutate(state,change["path"]!.array![...],change)}
            var world=try LocalWorldState(state:state)
            try check(GameDataBundle.hash(world.state.encoded())==record["pre_world_sha256"]!.string!,id+" declared input")
            for step in record["steps"]!.array! {
                let before=world,bytes=try before.encoded(),action=step["action"]!.string!,args=step["arguments"]!
                if let key=args["player_key"]?.integer {
                    if step["quote_before"] != .null {
                        try compare(LocalContractDecisions.quote(world:world,playerKey:Int(key)),step["quote_before"]!,id+" quote before")
                    } else if let expected=step["quote_error_class"]?.string {
                        var caught:String?;do{_ = try LocalContractDecisions.quote(world:world,playerKey:Int(key))}catch{caught=sourceClass(error)}
                        try check(caught==expected,id+" quote guard")
                    }
                }
                var caught:String?
                do{world=try apply(before,action,args,countries)}catch{guard let mapped=sourceClass(error)else{throw error};caught=mapped}
                if let expected=step["error_class"]?.string {
                    try check(caught==expected,id+" actual exception class");try check(world==before && world.encoded()==bytes,id+" error discards entire attempt")
                    if step["raw_attempt_mutated"] == .bool(true){rawMutatingErrors += 1};rejections += 1
                } else {
                    try check(caught==nil,id+" successful source mutation")
                    try compare(world.state,step["expected_world"]!,id+".world");successes += 1
                }
                try check(GameDataBundle.hash(world.state.encoded())==step["committed_world_sha256"]!.string!,id+" complete committed hash")
                try check(before.encoded()==bytes,id+" original value immutable")
                if let key=args["player_key"]?.integer {
                    if step["quote_after"] != .null {try compare(LocalContractDecisions.quote(world:world,playerKey:Int(key)),step["quote_after"]!,id+" quote after")}
                    else{try check((try? LocalContractDecisions.quote(world:world,playerKey:Int(key)))==nil,id+" removed/agreed target no longer pending")}
                    try compare(world.state["economy"]?["last_contract_outcome"] ?? .null,step["outcome"]!,id+" actual contract outcome")
                }
                try check(step["float_count"]?.integer==0,id+" observed source numeric types")
            }
            cases += 1
        }
        try check(cases==20 && successes==12 && rejections==18 && rawMutatingErrors==4,"all actual successes,guards and discarded raw normalization")
        print("PASS local club choices: \(checks) checks; \(cases) cases; \(successes) committed steps; \(rejections) rejected steps; \(rawMutatingErrors) raw-mutating errors discarded")
    }
}
