import Foundation

/// 具の種類。大きさ・重さ・止まりやすさ・曲がりやすさが違う（scripts/sim/physics.py と同じ値）
enum Kind: String, Codable, CaseIterable, Sendable, Hashable {
    case cabbage, tofu, meatball, shrimp, shiitake, leek, mochi

    var radius: Double {
        switch self {
        case .cabbage: 15
        case .tofu: 14
        case .meatball: 13
        case .shrimp: 13
        case .shiitake: 14
        case .leek: 12
        case .mochi: 14
        }
    }

    var mass: Double {
        switch self {
        case .cabbage: 1.0
        case .tofu: 0.7
        case .meatball: 1.6
        case .shrimp: 0.8
        case .shiitake: 0.8
        case .leek: 0.9
        case .mochi: 1.2
        }
    }

    /// 1 秒あたりの減速（大きいほど止まりやすい）
    var friction: Double {
        switch self {
        case .cabbage: 60
        case .tofu: 80
        case .meatball: 56
        case .shrimp: 62
        case .shiitake: 70
        case .leek: 48
        case .mochi: 92
        }
    }

    var curl: Double {
        switch self {
        case .cabbage: 0.5
        case .tofu: 0.2
        case .meatball: 0.35
        case .shrimp: 1.3
        case .shiitake: 0.7
        case .leek: 0.5
        case .mochi: 0.3
        }
    }
}

/// 卓の上の 1 つ（具か、動かない氷のかたまり）
struct Body: Equatable, Sendable {
    var kind: Kind?
    var x: Double
    var y: Double
    var vx: Double = 0
    var vy: Double = 0
    var spin: Double = 0
    var alive = true
    let r: Double
    let m: Double
    let mu: Double
    let curl: Double
    let fixed: Bool

    init(kind: Kind, x: Double, y: Double) {
        self.kind = kind
        self.x = x
        self.y = y
        r = kind.radius
        m = kind.mass
        mu = kind.friction
        curl = kind.curl
        fixed = false
    }

    init(chunkAt x: Double, _ y: Double, radius: Double) {
        kind = nil
        self.x = x
        self.y = y
        r = radius
        m = 1
        mu = 0
        curl = 0
        fixed = true
    }

    var isMoving: Bool { alive && (vx != 0 || vy != 0) }
    var speed: Double { (vx * vx + vy * vy).squareRoot() }
}

/// 1 こまの中で起きたこと（手応えに使う）
enum TableEvent: Equatable, Sendable {
    /// 具どうしが当たった（強さ＝近づく速さ）
    case clack(strength: Double)
    /// 氷のかたまり・卓のふちに当たった
    case thud(strength: Double)
    /// 卓から落ちた
    case fell(index: Int)
}

/// 氷の卓。決まった物理（同じ投げ方なら同じ所に止まる）
struct Table: Equatable, Sendable {
    static let width = 360.0
    static let height = 640.0
    static let launchPoint = (x: 180.0, y: 52.0)
    static let dt = 1.0 / 60.0
    static let curlForce = 14.0
    static let sweepFriction = 0.86
    static let sweepCurl = 0.5
    static let restitution = 0.85
    static let fixedRestitution = 0.6
    static let wallRestitution = 0.45
    static let wallKeep = 0.92
    static let minSpeed = 140.0
    static let speedRange = 200.0
    static let maxTime = 14.0
    static let aimRange = 0.3

    var bodies: [Body]
    /// いま投げてすべっている具の番号
    var thrown: Int?
    var time = 0.0

    init(bodies: [Body]) {
        self.bodies = bodies
    }

    var isMoving: Bool { bodies.contains { $0.isMoving } }

    static func throwVelocity(aim: Double, power: Double) -> (vx: Double, vy: Double) {
        let v0 = minSpeed + speedRange * power
        let n = (aim * aim + 1.0).squareRoot()
        return (v0 * aim / n, v0 * 1.0 / n)
    }

    /// 手前から 1 つ投げる。aim は -0.3〜0.3（右が +）、power は 0〜1、spin は -1 か +1
    mutating func launch(_ kind: Kind, aim: Double, power: Double, spin: Double) {
        var b = Body(kind: kind, x: Self.launchPoint.x, y: Self.launchPoint.y)
        let v = Self.throwVelocity(aim: max(-Self.aimRange, min(Self.aimRange, aim)), power: max(0, min(1, power)))
        b.vx = v.vx
        b.vy = v.vy
        b.spin = spin
        bodies.append(b)
        thrown = bodies.count - 1
        time = 0
    }

    /// 1 こま進める（1/60 秒）
    @discardableResult
    mutating func step(sweeping: Bool) -> [TableEvent] {
        var events: [TableEvent] = []
        let dt = Self.dt
        for i in bodies.indices where !bodies[i].fixed {
            var b = bodies[i]
            var sp = (b.vx * b.vx + b.vy * b.vy).squareRoot()
            guard sp > 0, b.alive else { continue }
            let sw = sweeping && i == thrown
            if b.spin != 0 {
                let k = b.spin * b.curl * Self.curlForce * (sw ? Self.sweepCurl : 1.0)
                let dx = b.vx / sp
                let dy = b.vy / sp
                b.vx = b.vx + dy * k * dt
                b.vy = b.vy + (-dx) * k * dt
                sp = (b.vx * b.vx + b.vy * b.vy).squareRoot()
            }
            let dec = b.mu * (sw ? Self.sweepFriction : 1.0) * dt
            if sp <= dec {
                b.vx = 0
                b.vy = 0
            } else {
                let f = (sp - dec) / sp
                b.vx = b.vx * f
                b.vy = b.vy * f
            }
            b.x = b.x + b.vx * dt
            b.y = b.y + b.vy * dt
            if b.x < b.r {
                events.append(.thud(strength: abs(b.vx)))
                b.x = b.r
                b.vx = -b.vx * Self.wallRestitution
                b.vy = b.vy * Self.wallKeep
            }
            if b.x > Self.width - b.r {
                events.append(.thud(strength: abs(b.vx)))
                b.x = Self.width - b.r
                b.vx = -b.vx * Self.wallRestitution
                b.vy = b.vy * Self.wallKeep
            }
            if b.y > Self.height + b.r || b.y < -b.r {
                b.alive = false
                b.vx = 0
                b.vy = 0
                events.append(.fell(index: i))
            }
            bodies[i] = b
        }
        let n = bodies.count
        for i in 0..<n {
            for j in (i + 1)..<max(i + 1, n) {
                if let e = collide(i, j) { events.append(e) }
            }
        }
        time += dt
        return events
    }

    private mutating func collide(_ i: Int, _ j: Int) -> TableEvent? {
        var a = bodies[i]
        var b = bodies[j]
        if a.fixed && b.fixed { return nil }
        guard a.alive && b.alive else { return nil }
        let dx = b.x - a.x
        let dy = b.y - a.y
        let d2 = dx * dx + dy * dy
        let rr = a.r + b.r
        guard d2 < rr * rr && d2 > 0 else { return nil }
        let d = d2.squareRoot()
        let nx = dx / d
        let ny = dy / d
        if a.fixed || b.fixed {
            let sgn = a.fixed ? 1.0 : -1.0
            var mv = a.fixed ? b : a
            let vn = (mv.vx * nx + mv.vy * ny) * sgn
            var event: TableEvent?
            if vn < 0 {
                mv.vx = mv.vx - (1.0 + Self.fixedRestitution) * vn * nx * sgn
                mv.vy = mv.vy - (1.0 + Self.fixedRestitution) * vn * ny * sgn
                mv.spin = 0
                event = .thud(strength: -vn)
            }
            let ov = rr - d
            mv.x = mv.x + ov * nx * sgn
            mv.y = mv.y + ov * ny * sgn
            if a.fixed { bodies[j] = mv } else { bodies[i] = mv }
            return event
        }
        let rel = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
        let invi = 1.0 / a.m
        let invj = 1.0 / b.m
        var event: TableEvent?
        if rel < 0 {
            let jj = -(1.0 + Self.restitution) * rel / (invi + invj)
            a.vx = a.vx - jj * invi * nx
            a.vy = a.vy - jj * invi * ny
            b.vx = b.vx + jj * invj * nx
            b.vy = b.vy + jj * invj * ny
            a.spin = 0
            b.spin = 0
            event = .clack(strength: -rel)
        }
        let corr = (rr - d) / (invi + invj)
        a.x = a.x - corr * invi * nx
        a.y = a.y - corr * invi * ny
        b.x = b.x + corr * invj * nx
        b.y = b.y + corr * invj * ny
        bodies[i] = a
        bodies[j] = b
        return event
    }

    /// 止まるまで進める（テスト・解の確かめ・自動の解き手）。sweep は投げた具をずっとみがく
    mutating func settle(sweep: Bool) {
        time = 0
        while time < Self.maxTime {
            if !isMoving { break }
            step(sweeping: sweep)
        }
        stopAll()
    }

    /// 止める（時間切れのとき）。落ちた具を除く
    mutating func stopAll() {
        for i in bodies.indices {
            bodies[i].vx = 0
            bodies[i].vy = 0
            bodies[i].spin = 0
        }
        bodies.removeAll { !$0.alive }
        thrown = nil
    }
}
