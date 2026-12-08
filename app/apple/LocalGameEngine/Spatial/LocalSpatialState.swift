import Foundation

internal typealias LocalSpatialPoint = (x: Int,y: Int)
internal enum LocalPitch {
    static let length = 10500, width = 6800
    static func x(_ value: Int) -> Int { max(0,min(length,value)) }
    static func y(_ value: Int) -> Int { max(0,min(width,value)) }
    static func percentX(_ value: Int) -> Int { LocalPHPNumber.round(Double(x(value))*100/Double(length)) }
    static func percentY(_ value: Int) -> Int { LocalPHPNumber.round(Double(y(value))*100/Double(width)) }
    static func distance(_ fromX: Int, _ fromY: Int, _ toX: Int, _ toY: Int) -> Int { LocalPHPNumber.round(sqrt(Double((toX-fromX)*(toX-fromX)+(toY-fromY)*(toY-fromY)))) }
}
internal final class LocalSpatialPlayer {
    let key: Int, side: String
    var role: String, x: Int, y: Int, targetX: Int, targetY: Int
    var energy = 255, state = 0, dismissed = false, impairment = 0, markingTarget: Int?
    init(key: Int, side: String, role: String, x: Int, y: Int, targetX: Int, targetY: Int, markingTarget: Int? = nil) {
        self.key = key; self.side = side; self.role = role; self.x = x; self.y = y; self.targetX = targetX; self.targetY = targetY; self.markingTarget = markingTarget
    }
    var active: Bool { !dismissed }
    @discardableResult func move(fitness: Int, sprinting: Bool = false, manMarking: Bool = false) -> Int {
        guard active else { return 0 }
        let distance = LocalPitch.distance(x,y,targetX,targetY)
        guard distance != 0 else { return 0 }
        let energyFactor = 128+energy/2, fitnessFactor = 128+max(0,min(255,fitness))/2, impairmentFactor = max(96,256-impairment)
        let maximum = max(12,(sprinting ? 48 : 32)*energyFactor*fitnessFactor*impairmentFactor/(256*256*256)), step = min(distance,maximum)
        x = LocalPitch.x(x+(targetX-x)*step/distance); y = LocalPitch.y(y+(targetY-y)*step/distance)
        let cost = max(1,step/20)+(sprinting ? 1 : 0)+(manMarking ? 1 : 0)
        energy = max(0,energy-cost)
        return step
    }
}
/// PHP arrays preserve insertion order, including replacement-at-end after substitution.
internal final class LocalSpatialRoster {
    private(set) var ordered: [LocalSpatialPlayer] = []
    private var byKey: [Int:LocalSpatialPlayer] = [:]
    subscript(_ key: Int) -> LocalSpatialPlayer? { byKey[key] }
    func insert(_ player: LocalSpatialPlayer) {
        if let index = ordered.firstIndex(where:{ $0.key == player.key }) { ordered[index] = player }
        else { ordered.append(player) }
        byKey[player.key] = player
    }
    func remove(_ key: Int) { byKey.removeValue(forKey:key); ordered.removeAll { $0.key == key } }
}
internal final class LocalSpatialBall {
    var kind: String, x: Int, y: Int, z = 0, owner: Int?
    var startX: Int, startY: Int, targetX: Int, targetY: Int, startedTick: Int, arrivalTick: Int
    var intendedReceiver: Int?, action = "control", trajectoryHeight = 0
    init(owner: Int, x: Int, y: Int, tick: Int) {
        kind = "controlled"; self.owner = owner; self.x = x; self.y = y; startX = x; startY = y; targetX = x; targetY = y; startedTick = tick; arrivalTick = tick
    }
    func launch(_ action: String, receiver: Int?, targetX: Int, targetY: Int, tick: Int, duration: Int, height: Int) {
        kind = "in-flight"; owner = nil; startX = x; startY = y
        self.targetX = LocalPitch.x(targetX); self.targetY = LocalPitch.y(targetY); startedTick = tick; arrivalTick = tick+max(1,duration)
        intendedReceiver = receiver; self.action = action; trajectoryHeight = max(0,height); z = 0
    }
    @discardableResult func advance(_ tick: Int) -> Bool {
        guard kind == "in-flight" else { return false }
        let duration = max(1,arrivalTick-startedTick), progress = min(duration,max(0,tick-startedTick))
        x = LocalPitch.x(startX+(targetX-startX)*progress/duration); y = LocalPitch.y(startY+(targetY-startY)*progress/duration)
        z = trajectoryHeight == 0 ? 0 : max(0,4*trajectoryHeight*progress*(duration-progress)/(duration*duration))
        return tick >= arrivalTick
    }
    func control(owner: Int, x: Int, y: Int, tick: Int) {
        kind = "controlled"; self.owner = owner; self.x = LocalPitch.x(x); self.y = LocalPitch.y(y); z = 0; startedTick = tick; arrivalTick = tick
        intendedReceiver = nil; action = "control"; trajectoryHeight = 0
    }
}
