import Foundation

/// Stable source MatchReportIdentity; ownership is separately supplied by the opaque store proof.
internal enum LocalOwnedMatchSummary {
    typealias V=LocalJSONValue
    static func integer(_ value:V?,_ minimum:Int64=0,_ maximum:Int64=9_007_199_254_740_991)throws->Int64 {
        guard let n=value?.integer,n>=minimum,n<=maximum else{throw LocalBackendFailure.invalidEvidence};return n
    }
    static func text(_ value:V?)throws->String {guard let s=value?.string,!s.isEmpty,s.utf8.count<=4096 else{throw LocalBackendFailure.invalidEvidence};return s}
    static func digest(_ family:String,_ values:[V])throws->String {
        // Match identity uses PHP JSON_UNESCAPED_SLASHES (Unicode remains escaped).
        func json(_ value:V)throws->String {
            switch value {
            case .string(let s):
                var out="\""
                for unit in s.utf16 {switch unit {case 34:out+="\\\"";case 92:out+="\\\\";case 8:out+="\\b";case 9:out+="\\t";case 10:out+="\\n";case 12:out+="\\f";case 13:out+="\\r";case 0...31,128...65535:out+=String(format:"\\u%04x",unit);default:out+=String(UnicodeScalar(unit)!)} };return out+"\""
            case .array(let a):return try "["+a.map(json).joined(separator:",")+"]"
            case .null:return "null"
            case .integer(let n):return String(n)
            default:throw LocalBackendFailure.invalidEvidence
            }
        }
        return try GameDataBundle.hash(Data((family+"\n"+json(.array(values))+"\n").utf8))
    }
    static func identity(report:V,home:V,away:V)throws->V {
        guard report.object != nil,report["report_version"] == .integer(2),report["engine_version"] == .string("spatial_v1"),let timeline=report["timeline"]?.array else{throw LocalBackendFailure.invalidEvidence}
        var effect:[String:V]=[:]
        effect["fixture_index"] = .integer(try integer(report["fixture_index"],-4))
        let date=try text(report["fixture_date"])
        let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.calendar=Calendar(identifier:.gregorian);f.timeZone=TimeZone(secondsFromGMT:0);f.dateFormat="yyyy-MM-dd";f.isLenient=false
        guard date.range(of:"^[0-9]{4}-[0-9]{2}-[0-9]{2}$",options:.regularExpression) != nil,!date.hasPrefix("0000"),let parsed=f.date(from:date),f.string(from:parsed)==date else{throw LocalBackendFailure.invalidEvidence}
        effect["fixture_date"] = .string(date);effect["competition"] = .string(try text(report["competition"]))
        effect["competition_round"] = .integer(try integer(report["competition_round"]))
        let h=try integer(home),a=try integer(away);guard h != a else{throw LocalBackendFailure.invalidEvidence}
        effect["home_club_key"] = .integer(h);effect["away_club_key"] = .integer(a)
        for key in ["home_club","away_club"]{effect[key] = .string(try text(report[key]))}
        for key in ["home_goals","away_goals"]{effect[key] = .integer(try integer(report[key]))}
        guard let penalties=report["penalties"]else{throw LocalBackendFailure.invalidEvidence}
        var tuple:V = .null
        if penalties != .null {
            guard penalties.object != nil else{throw LocalBackendFailure.invalidEvidence}
            let home=try integer(penalties["home"]),away=try integer(penalties["away"])
            guard home != away,penalties["winner"] == .string(home>away ? "home":"away")else{throw LocalBackendFailure.invalidEvidence}
            effect["penalties"] = .object(["home":.integer(home),"away":.integer(away),"winner":penalties["winner"]!]);tuple = .array([.integer(home),.integer(away),penalties["winner"]!])
        }else{effect["penalties"] = .null}
        effect["engine_version"] = .string("spatial_v1");effect["final_seed"] = .integer(try integer(report["final_seed"],0,65535));effect["report_version"] = .integer(2)
        let ids=try timeline.enumerated().map { i,row -> V in guard row.object != nil,row["action_id"] == .string(String(format:"A%03d",i+1))else{throw LocalBackendFailure.invalidEvidence};return row["action_id"]! }
        effect["action_count"] = .integer(Int64(ids.count));effect["action_ids_sha256"] = .string(try digest("career-match-actions:v1",ids))
        let keys=["report_version","fixture_index","fixture_date","competition","competition_round","home_club_key","away_club_key","home_club","away_club","home_goals","away_goals"]
        effect["report_identity_sha256"] = .string(try digest("career-match-report:v1",keys.map{effect[$0]!}+[tuple,effect["engine_version"]!,effect["final_seed"]!,effect["action_count"]!,effect["action_ids_sha256"]!]))
        return .object(effect)
    }
    static func indexed(_ value:V?,_ index:Int)->V? {if let rows=value?.array{return rows.indices.contains(index) ? rows[index]:nil};return value?.object?[String(index)]}
    static func retained(_ record:LocalCareerRecord,_ index:Int)throws->V {
        let world=record.world.state
        let report=index<0 ? indexed(world["calendar"]?["friendly_match_reports"],index+4):indexed(world["match_reports"],index)
        guard let report,report.object != nil else{throw LocalBackendFailure.invalidEvidence};return report
    }
    static func validateMatch(_ operation:SQLiteOwnedBackendOperation)throws->V {
        guard operation.descriptor.request.family == "match"else{throw LocalBackendFailure.unavailable}
        return try validateMatch(record:operation.record,outcome:operation.outcome)
    }
    static func validateMatch(record:LocalCareerRecord,outcome:LocalBackendOutcome)throws->V {
        guard outcome.value["family"] == .string("match"),let index=outcome.value["fixture_index"]?.integer,let i=Int(exactly:index),let compact=record.compact else{throw LocalBackendFailure.unavailable}
        let expected=outcome.value["report_identity"]!
        guard try identity(report:compact,home:expected["home_club_key"]!,away:expected["away_club_key"]!) == expected else{throw LocalBackendFailure.invalidEvidence}
        if outcome.value["season_advanced"] != .bool(true) {
            guard try identity(report:retained(record,i),home:expected["home_club_key"]!,away:expected["away_club_key"]!) == expected else{throw LocalBackendFailure.invalidEvidence}
        }
        return compact
    }
    static func project(_ operation:SQLiteOwnedBackendOperation)throws->V {
        let report=try validateMatch(operation)
        guard let actions=report["timeline"]?.array,actions.count<=1000 else{throw LocalBackendFailure.invalidEvidence}
        let timeline=try actions.map { action -> V in
            let minute=try integer(action["minute"],0,180);_=try text(action["outcome"])
            let commentary=LocalTimelineProjector.commentary(action);guard !commentary.isEmpty,commentary.utf8.count<=4096 else{throw LocalBackendFailure.invalidEvidence}
            return .object(["action_id":action["action_id"]!,"minute":.integer(minute),"commentary":.string(commentary)])
        }
        let value:V = .object(["schema_version":.integer(1),"representation":.string("compact"),"account_key":.string(operation.accountKey),"genesis_id":.string(operation.genesisID),"career_id":.string(operation.record.careerID),"operation_id":.string(operation.descriptor.operationID),"intent_sha256":.string(try operation.descriptor.intent),"rule_fingerprint":.string(operation.descriptor.context.fingerprint),"source_reference":operation.command.source?.json ?? .null,"result_reference":operation.reference.json,"original_expected_account_revision":.integer(operation.command.reservedRevision-1),"reserved_account_revision":.integer(operation.command.reservedRevision),"original_published_account_revision":.integer(operation.publishedAccountRevision),"current_account_revision":.integer(operation.observedAccountRevision),"effect":operation.outcome.value["report_identity"]!,"timeline":.array(timeline)])
        _=try LocalStoreCodec.bytes(value,maximumBytes:512*1024);return value
    }
}
