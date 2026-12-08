import Foundation

internal enum LocalSpatialPositioning {
    static func anchor(role: String, occurrence: Int, side: String, attacking: Bool, tactics: [String:String], swapped: Bool = false) -> LocalSpatialPoint {
        var x: Int, y: Int
        switch role {
        case "Goalkeeper":(x,y) = (600,3400); case "Left back":(x,y) = (2350,1250); case "Right back":(x,y) = (2350,5550)
        case "Centre back":(x,y) = (2350,occurrence < 3 ? [2450,4350,3400][occurrence] : 3400)
        case "Defensive midfield":(x,y) = (3850,occurrence == 0 ? 2850 : 3950)
        case "Left midfield":(x,y) = (5000,1250); case "Right midfield":(x,y) = (5000,5550)
        case "Centre midfield":(x,y) = (5100,occurrence < 3 ? [2200,4600,3400][occurrence] : 3400)
        case "Attacking midfield":(x,y) = (6400,occurrence == 0 ? 2800 : 4000)
        case "Left wing":(x,y) = (7350,750); case "Right wing":(x,y) = (7350,6050)
        case "Centre forward":(x,y) = (7900,occurrence == 0 ? 2800 : 4000)
        default:(x,y) = (8400,occurrence == 0 ? 2600 : 4200)
        }
        let keeper = role == "Goalkeeper", defender = ["Left back","Right back","Centre back"].contains(role), holding = role == "Defensive midfield", midfield = ["Left midfield","Right midfield","Centre midfield"].contains(role)
        if attacking { x += keeper ? 0 : defender ? 450 : holding ? 650 : 900 }
        if tactics["positioning"] == "push-forward" { x += keeper ? 220 : defender ? 400 : holding ? 450 : midfield ? 500 : 350 }
        else { x += keeper ? -280 : defender ? -350 : holding ? -300 : midfield ? -200 : -100 }
        let left = (side == "home") != swapped
        return (LocalPitch.x(left ? x : LocalPitch.length-x),LocalPitch.y(left ? y : LocalPitch.width-y))
    }
    static func pressingAdvance(_ role: String, full: Bool, push: Bool) -> Int {
        guard full else { return 0 }
        let value = role == "Goalkeeper" ? 0 : ["Left back","Right back","Centre back"].contains(role) ? 280 : role == "Defensive midfield" ? 420 : ["Left midfield","Right midfield","Centre midfield"].contains(role) ? 560 : 720
        return push ? value : value/2
    }
    static func attraction(_ role: String, rank: Int, owns: Bool, attacking: Bool, full: Bool, ownHalf: Bool, push: Bool) -> Int {
        if role == "Goalkeeper" { return 5 }; if owns { return 78 }
        if attacking { return rank == 0 ? 42 : rank <= 2 ? 30 : rank <= 4 ? 21 : 14 }
        if full { let a = push ? [74,52,36] : [54,37,25]; return rank == 0 ? a[0] : rank == 1 ? a[1] : rank <= 3 ? a[2] : 13 }
        if ownHalf { return rank == 0 ? 55 : rank == 1 ? 34 : rank <= 3 ? 23 : 13 }
        let a = push ? [30,22,16] : [14,10,8]; return rank == 0 ? a[0] : rank == 1 ? a[1] : rank <= 3 ? a[2] : 8
    }
    static func defensiveLine(_ targets: [Int]) -> Int {
        let sorted = targets.sorted(), middle = sorted.count/2
        return sorted.count%2 == 0 ? (sorted[middle-1]+sorted[middle])/2 : sorted[middle]
    }
    static func align(_ target: Int, line: Int, trap: Bool) -> Int { let tolerance = trap ? 100 : 280; return max(line-tolerance,min(line+tolerance,target)) }
    static func markingPosition(base: LocalSpatialPoint, opponent: LocalSpatialPoint, role: String, direction: Int) -> LocalSpatialPoint {
        if role == "Goalkeeper" { return base }
        let values = ["Left back","Centre back","Right back"].contains(role) ? [325,800,700] : role == "Defensive midfield" ? [350,1000,850] : ["Left midfield","Centre midfield","Right midfield"].contains(role) ? [375,1200,1000] : [400,900,900]
        return (LocalPitch.x(max(base.x-values[1],min(base.x+values[1],opponent.x-direction*values[0]))),LocalPitch.y(max(base.y-values[2],min(base.y+values[2],opponent.y))))
    }
    static func keepOnside(_ target: Int, ballX: Int, opponents: [Int], direction: Int) -> Int {
        if opponents.count < 2 { return target }
        if (direction == 1 && target <= LocalPitch.length/2)||(direction == -1 && target >= LocalPitch.length/2) { return target }
        let sorted = opponents.sorted()
        if direction == 1 { return min(target,max(ballX,sorted[sorted.count-2])-120) }
        return max(target,min(ballX,sorted[1])+120)
    }
    static func marking(_ roster: LocalSpatialRoster, home: [String:String], away: [String:String], assign: Bool) {
        for player in roster.ordered where !player.active || player.role == "Goalkeeper" { player.markingTarget = nil }
        for side in ["home","away"] {
            let tactics = side == "home" ? home : away
            let markers = roster.ordered.filter { $0.active && $0.side == side && $0.role != "Goalkeeper" }.sorted { $0.key < $1.key }
            if tactics["marking"] != "man-to-man" { for player in markers { player.markingTarget = nil }; continue }
            let targets = roster.ordered.filter { $0.active && $0.side != side && $0.role != "Goalkeeper" }.sorted { $0.key < $1.key }, targetKeys = Set(targets.map(\.key))
            let goalkeeper = roster.ordered.first { $0.active && $0.side == side && $0.role == "Goalkeeper" }
            let goalX = (goalkeeper?.x ?? 0) > LocalPitch.length/2 ? LocalPitch.length : 0
            var counts: [Int:Int] = [:]
            for marker in markers { if let key = marker.markingTarget, targetKeys.contains(key) { counts[key,default:0] += 1 } }
            var used = Set<Int>(), unassigned: [LocalSpatialPlayer] = []
            for marker in markers {
                if let key = marker.markingTarget, targetKeys.contains(key), (assign || counts[key] == 1), !used.contains(key) { used.insert(key); continue }
                marker.markingTarget = nil; if assign { unassigned.append(marker) }
            }
            var available = targets.filter { !used.contains($0.key) }
            while !unassigned.isEmpty && !available.isEmpty {
                var best: [Int]?
                for (mi,marker) in unassigned.enumerated() {
                    for (ti,target) in available.enumerated() {
                        let candidate = [LocalPitch.distance(marker.x,marker.y,target.x,target.y),abs(target.x-goalX),target.key,marker.key,mi,ti]
                        if best == nil || candidate.lexicographicallyPrecedes(best!) { best = candidate }
                    }
                }
                unassigned[best![4]].markingTarget = available[best![5]].key
                unassigned.remove(at:best![4]); available.remove(at:best![5])
            }
        }
    }
}
