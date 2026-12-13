import Foundation

/// 鍋（土鍋）。卓に埋まっていて、具が止まった所で煮え方が決まる
struct Pot: Equatable, Codable, Sendable {
    var x: Double
    var y: Double
    var r: Double

    static let centerZone = 0.4
    static let middleZone = 0.8

    enum Zone: Equatable, Sendable {
        /// まんなか：煮えごろ（3 点）
        case center
        /// よく煮える（2 点）
        case middle
        /// ふち：こげる（-1 点）
        case rim
    }

    func distance(_ x: Double, _ y: Double) -> Double {
        ((x - self.x) * (x - self.x) + (y - self.y) * (y - self.y)).squareRoot()
    }

    func zone(x: Double, y: Double) -> Zone? {
        let d = distance(x, y)
        if d > r { return nil }
        if d <= r * Self.centerZone { return .center }
        if d <= r * Self.middleZone { return .middle }
        return .rim
    }
}

/// 鍋の点（scripts/sim/physics.py の score と同じ決まり）
struct Tally: Equatable, Sendable {
    static let orderBonus = 4

    var points = 0
    var complete = false
    /// 注文の具で、鍋に入って数えたもの
    var filled = 0
    var centers = 0
    var burnt = 0
    /// 注文にない具・注文より多い具（味がにごる）
    var muddy = 0
    /// 注文のうち、まだ足りない数
    var missing: [Kind: Int] = [:]

    static func maxScore(order: [Kind: Int]) -> Int { order.values.reduce(0, +) * 3 + orderBonus }

    static func of(_ bodies: [Body], pot: Pot, order: [Kind: Int]) -> Tally {
        var inPot: [(d: Double, kind: Kind, zone: Pot.Zone)] = []
        for b in bodies where b.alive {
            guard let kind = b.kind, let z = pot.zone(x: b.x, y: b.y) else { continue }
            inPot.append((pot.distance(b.x, b.y), kind, z))
        }
        inPot.sort { $0.d < $1.d }
        var need = order
        var t = Tally()
        for item in inPot {
            if item.zone == .rim {
                t.points -= 1
                t.burnt += 1
                continue
            }
            if let n = need[item.kind], n > 0 {
                need[item.kind] = n - 1
                t.filled += 1
                if item.zone == .center {
                    t.points += 3
                    t.centers += 1
                } else {
                    t.points += 2
                }
            } else {
                t.points -= 1
                t.muddy += 1
            }
        }
        t.missing = need.filter { $0.value > 0 }
        t.complete = t.missing.isEmpty
        if t.complete { t.points += orderBonus }
        return t
    }

    /// 星：1 = 注文の半分以上、2 = 注文どおり、3 = 注文どおりで、半分以上がまんなか（ふち・にごりなし）
    func stars(order: [Kind: Int]) -> Int {
        let n = order.values.reduce(0, +)
        if complete && points >= Self.maxScore(order: order) - n / 2 { return 3 }
        if complete { return 2 }
        if filled * 2 >= n { return 1 }
        return 0
    }
}
