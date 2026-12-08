import Foundation

internal enum LocalWorldCompetitions {
    static func shuffled(_ values: [Int], seed: Int64, stream: String) throws -> [Int] {
        var result = values, rng = SeededRandom.named(baseSeed:seed,stream:stream)
        if result.count > 1 { for index in stride(from:result.count-1,through:1,by:-1) { result.swapAt(index,Int(try rng.between(0,Int64(index)))) } }
        return result
    }
    static func date(_ monthDay: String) -> String { (Int(monthDay.prefix(2))! < 7 ? "2027-" : "2026-") + monthDay }
    static func leagueFixtures(_ name: String, keys: [Int]) -> [[String:Any]] {
        var rotation = keys, first: [[String:Any]] = []
        var calendar = Calendar(identifier:.gregorian); calendar.timeZone = TimeZone(secondsFromGMT:0)!
        let anchor = calendar.date(from:DateComponents(year:2026,month:8,day:8))!
        func dateFor(_ week: Int) -> String {
            let parts = calendar.dateComponents([.year,.month,.day],from:calendar.date(byAdding:.day,value:week*7,to:anchor)!)
            return String(format:"%04d-%02d-%02d",parts.year!,parts.month!,parts.day!)
        }
        for round in 0..<(keys.count-1) {
            for match in 0..<(keys.count/2) {
                var home = rotation[match], away = rotation[rotation.count-1-match]
                if (round+match)%2 == 1 { swap(&home,&away) }
                first.append(["competition":name,"round":round+1,"date":dateFor(round),"home_club_key":home,"away_club_key":away,"home_goals":NSNull(),"away_goals":NSNull()])
            }
            rotation = [rotation[0],rotation.last!] + rotation.dropFirst().dropLast()
        }
        var result: [[String:Any]] = []
        for fixture in first {
            result.append(fixture)
            var second = fixture
            second["round"] = (fixture["round"] as! Int)+keys.count-1
            second["date"] = dateFor((fixture["round"] as! Int)-1+keys.count-1)
            second["home_club_key"] = fixture["away_club_key"]
            second["away_club_key"] = fixture["home_club_key"]
            result.append(second)
        }
        return result
    }
    static func initialize(seed: Int64, clubs: [[String:Any]], divisions: [[String:Any]], fixtures: inout [[String:Any]]) throws -> (cups:[String:Any], europe:[String:Any]) {
        let keys = divisions.map { $0["clubs"] as! [Int] }
        let nonleague = clubs.filter { $0["division"] as! String == "English non-league" }.map { $0["club_key"] as! Int }
        let superEnglish = keys[4].filter { clubs[$0]["country"] as! String == "England" }
        let dates = ["FA Cup":["10-14","11-04","12-02","12-23","01-13","02-10","03-06"],"League Cup":["08-12","08-19","09-09","09-30","10-21","11-11","11-25"]]
        var cups: [String:Any] = [:]
        for name in ["FA Cup","League Cup"] {
            let entries = name == "FA Cup" ? [nonleague,keys[3],keys[2],keys[1],keys[0]+superEnglish] : [keys[3],keys[2],keys[1],keys[0]]
            var seen = Set<Int>()
            let distinct = entries.flatMap { $0 }.filter { seen.insert($0).inserted }
            let participants = try shuffled(distinct,seed:seed,stream:"cup-draw-"+name)
            var target = 1
            while target*2 < participants.count { target *= 2 }
            let playingCount = (participants.count-target)*2
            var remaining = participants.count, rounds = 0
            while remaining > 1 { remaining = (remaining+1)/2; rounds += 1 }
            let round = 7-rounds+1
            let playing = Array(participants.prefix(playingCount)), byes = Array(participants.dropFirst(playingCount))
            var indexes: [Int] = []
            for index in stride(from:0,to:playing.count,by:2) {
                indexes.append(fixtures.count)
                fixtures.append(["competition":name,"round":round,"date":date(dates[name]![round-1]),"home_club_key":playing[index],"away_club_key":playing[index+1],"home_goals":NSNull(),"away_goals":NSNull(),"winner_club_key":NSNull(),"knockout":true,"is_final":round == 7 && playing.count == 2 && byes.isEmpty])
            }
            cups[name] = ["entry_rounds":entries,"winner":NSNull(),"current_round":round,"fixture_indexes":indexes,"byes":byes,"rounds":[String(round):indexes]]
        }
        // At a new world's zero table all sporting tie-breakers resolve to club key.
        let premier = keys[0].sorted(), euro = keys[4].sorted()
        let names = ["European Cup","Cup Winners' Cup","UEFA Cup"]
        var used = Set<Int>(), fields: [[Int]] = []
        for (index,range) in [(0,0..<4),(1,4..<8),(2,8..<16)] {
            var field: [Int] = []
            for key in euro[range] where used.insert(key).inserted { field.append(key) }
            let preferred = index == 2 ? premier[1] : premier[0]
            if let domestic = (!used.contains(preferred) ? preferred : premier.first { !used.contains($0) }) { field.append(domestic); used.insert(domestic) }
            if index == 2, let next = premier.first(where:{ !used.contains($0) }) { field.append(next); used.insert(next) }
            fields.append(field)
        }
        var pool = try shuffled(clubs.filter { $0["division"] as! String == "European non-league" && !used.contains($0["club_key"] as! Int) }.map { $0["club_key"] as! Int },seed:seed,stream:"european-draw-qualification-season-1")
        for index in 0..<3 {
            while fields[index].count < 32 && !pool.isEmpty {
                let key = pool.removeFirst()
                if used.insert(key).inserted { fields[index].append(key) }
            }
        }
        let knockout = [["09-02","09-09"],["10-07","10-14"],["11-04","11-11"],["12-02","12-09"],["01-13","01-27"]]
        var europe: [String:Any] = [:]
        for (index,name) in names.enumerated() {
            var reserved: [[String:Any]] = []
            for round in 1...(index == 0 ? 2 : index == 1 ? 4 : 5) {
                for leg in 1...2 { reserved.append(["stage":"round-\(round)","round":round,"leg":leg,"date":date(knockout[round-1][leg-1])]) }
            }
            if index == 0 {
                for md in ["11-04","11-18","12-02","12-16","01-13","01-27"] { reserved.append(["stage":"group-phase","round":3,"leg":NSNull(),"date":date(md)]) }
                reserved.append(["stage":"final","round":4,"leg":NSNull(),"date":date("03-13")])
            } else if index == 1 { reserved.append(["stage":"final","round":5,"leg":NSNull(),"date":date("01-27")]) }
            let participants = try shuffled(fields[index],seed:seed,stream:"european-draw-season-1-\(name)-1")
            var indexes: [Int] = [], ties: [[String:Any]] = []
            for offset in stride(from:0,to:participants.count,by:2) {
                let a = participants[offset], b = participants[offset+1]
                let tie = name.replacingOccurrences(of:" ",with:"-").replacingOccurrences(of:"'",with:"").lowercased()+"-1-\(offset/2)"
                let first = fixtures.count
                for leg in 1...2 {
                    indexes.append(fixtures.count)
                    fixtures.append(["competition":name,"round":1,"date":date(knockout[0][leg-1]),"home_club_key":leg == 1 ? a : b,"away_club_key":leg == 1 ? b : a,"home_goals":NSNull(),"away_goals":NSNull(),"winner_club_key":NSNull(),"knockout":false,"is_final":false,"european_tie_key":tie,"leg":leg,"deciding_leg":leg == 2])
                }
                ties.append(["tie_key":tie,"team_a":a,"team_b":b,"first_leg_fixture_index":first,"second_leg_fixture_index":first+1,"winner_club_key":NSNull(),"resolved_by":NSNull()])
            }
            europe[name] = ["entrants":fields[index],"holder":NSNull(),"winner":NSNull(),"stage":"round-1","round":1,"fixture_indexes":indexes,"ties":ties,"groups":[],"completed_stages":[],"reserved_dates":reserved]
        }
        return (cups,europe)
    }
}
