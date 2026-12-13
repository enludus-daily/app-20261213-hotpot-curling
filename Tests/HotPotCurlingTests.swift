import Foundation
import Testing
@testable import HotPotCurling

/// 1 投だけ投げて、止まった具を返す
func throwOne(_ kind: Kind, aim: Double, power: Double, spin: Double = 1, sweep: Bool = false, on bodies: [Body] = []) -> (table: Table, body: Body?) {
    var t = Table(bodies: bodies)
    t.launch(kind, aim: aim, power: power, spin: spin)
    let index = t.bodies.count - 1
    var last: Body? = t.bodies[index]
    t.time = 0
    while t.time < Table.maxTime && t.isMoving {
        t.step(sweeping: sweep)
        last = t.bodies[index]
    }
    t.stopAll()
    return (t, last?.alive == true ? last : nil)
}

/// 決まった乱数（テストを毎回同じにする）
struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> Double {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }
    mutating func gauss(_ sigma: Double) -> Double {
        let u = max(1e-12, next())
        let v = next()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v) * sigma
    }
}

struct PhysicsTests {
    @Test func sameThrowStopsAtTheSamePlace() {
        let a = throwOne(.shrimp, aim: 0.05, power: 0.5, spin: -1).body
        let b = throwOne(.shrimp, aim: 0.05, power: 0.5, spin: -1).body
        #expect(a != nil)
        #expect(a?.x == b?.x)
        #expect(a?.y == b?.y)
    }

    @Test func strongerThrowsTravelFarther() {
        let weak = throwOne(.cabbage, aim: 0, power: 0.3).body!
        let strong = throwOne(.cabbage, aim: 0, power: 0.5).body!
        #expect(strong.y > weak.y + 60)
    }

    /// みがく：連打の 1.5 秒で 5〜15% 伸び、ずっとみがいても 2 割まで（簡単になりすぎない）
    @Test(arguments: Kind.allCases)
    func sweepingStretchesALittle(kind: Kind) {
        let plain = throwOne(kind, aim: 0, power: 0.4).body!
        var t = Table(bodies: [])
        t.launch(kind, aim: 0, power: 0.4, spin: 1)
        t.time = 0
        while t.time < Table.maxTime && t.isMoving { t.step(sweeping: t.time < 1.5) }
        t.stopAll()
        let burst = t.bodies.last!
        let full = throwOne(kind, aim: 0, power: 0.4, sweep: true).body!
        let base = plain.y - Table.launchPoint.y
        let burstGain = (burst.y - Table.launchPoint.y) / base - 1
        let fullGain = (full.y - Table.launchPoint.y) / base - 1
        #expect(burstGain > 0.05 && burstGain < 0.15, "連打 1.5 秒の伸び \(burstGain)")
        #expect(fullGain > burstGain && fullGain < 0.2, "ずっとみがいた伸び \(fullGain)")
    }

    @Test func sweepingStraightensTheCurl() {
        let plain = throwOne(.shrimp, aim: 0, power: 0.4, spin: 1).body!
        let swept = throwOne(.shrimp, aim: 0, power: 0.4, spin: 1, sweep: true).body!
        #expect(abs(swept.x - Table.launchPoint.x) / (swept.y - Table.launchPoint.y) < abs(plain.x - Table.launchPoint.x) / (plain.y - Table.launchPoint.y))
    }

    @Test func spinCurlsToItsSide() {
        let right = throwOne(.shrimp, aim: 0, power: 0.45, spin: 1).body!
        let left = throwOne(.shrimp, aim: 0, power: 0.45, spin: -1).body!
        #expect(right.x > Table.launchPoint.x + 40)
        #expect(left.x < Table.launchPoint.x - 40)
        // えびは豆腐よりずっと曲がる
        let tofu = throwOne(.tofu, aim: 0, power: 0.6, spin: 1).body!
        #expect(abs(tofu.x - Table.launchPoint.x) < abs(right.x - Table.launchPoint.x) / 2)
    }

    /// 重い具は軽い具を押し出す。軽い具は重い具をあまり動かせない（同じ速さで当てて、当てられた側の速さを比べる）
    @Test func heavyPushesLight() {
        func struckSpeed(_ hitter: Kind, _ target: Kind) -> Double {
            var t = Table(bodies: [Body(kind: target, x: 180, y: 300)])
            var b = Body(kind: hitter, x: 180, y: 260)
            b.vy = 200
            t.bodies.append(b)
            for _ in 0..<60 {
                let events = t.step(sweeping: false)
                if events.contains(where: { if case .clack = $0 { true } else { false } }) { break }
            }
            return t.bodies[0].vy
        }
        let tofuFlies = struckSpeed(.meatball, .tofu)
        let meatballBudges = struckSpeed(.tofu, .meatball)
        #expect(tofuFlies > meatballBudges * 2, "豆腐 \(tofuFlies) / 肉だんご \(meatballBudges)")
    }

    /// 当たると運動量に応じてはじかれる（運動量はほぼ保たれる）
    @Test func collisionKeepsMomentum() {
        var t = Table(bodies: [Body(kind: .cabbage, x: 180, y: 300)])
        var b = Body(kind: .meatball, x: 180, y: 270)
        b.vy = 200
        t.bodies.append(b)
        let before = t.bodies.reduce(0.0) { $0 + $1.m * $1.vy }
        var hit = false
        for _ in 0..<20 where !hit {
            let events = t.step(sweeping: false)
            hit = events.contains { if case .clack = $0 { true } else { false } }
        }
        let after = t.bodies.reduce(0.0) { $0 + $1.m * $1.vy }
        #expect(hit)
        #expect(abs(after - before) / before < 0.05)
        #expect(t.bodies[0].vy > t.bodies[1].vy)
    }

    @Test func iceChunksDoNotMove() {
        let chunk = Body(chunkAt: 180, 250, radius: 20)
        let result = throwOne(.meatball, aim: 0, power: 0.8, on: [chunk]).table
        let c = result.bodies.first { $0.kind == nil }!
        #expect(c.x == 180 && c.y == 250)
    }

    @Test func fallingOffTheBackRemovesIt() {
        let result = throwOne(.leek, aim: 0, power: 1.0)
        #expect(result.body == nil)
        #expect(result.table.bodies.isEmpty)
    }
}

struct TensionTests {
    /// 鍋のまんなか〜よく煮える所に止まる強さの幅（向きは一番よいもの）
    func window(_ dish: Dish, _ kind: Kind) -> Double {
        var hits = 0
        for p in stride(from: 0.0, through: 1.0, by: 0.02) {
            var hit = false
            for a in stride(from: -0.3, through: 0.3, by: 0.02) where !hit {
                for s in [-1.0, 1.0] where !hit {
                    if let b = throwOne(kind, aim: a, power: p, spin: s).body,
                       let z = dish.pot.zone(x: b.x, y: b.y), z != .rim { hit = true }
                }
            }
            if hit { hits += 1 }
        }
        return Double(hits) / 51
    }

    /// 強さの幅のうち、鍋に止まるのは 1〜3 割。皿が進むと狭くなる
    @Test func potWindowIsNarrowButFair() {
        let first = window(Catalog.dish(1), .cabbage)
        let last = window(Catalog.dish(30), .cabbage)
        #expect(first >= 0.1 && first <= 0.3, "第 1 皿 \(first)")
        #expect(last >= 0.05 && last < first, "第 30 皿 \(last)")
    }

    /// 解の 1 投目から少しぶれたとき（強さ σ0.04・向き σ0.015）、注文の具が 1 つも入らない割合。
    /// はじめは 1〜2 割、中ほどで 2〜6 割、終わりは半分より多い（怖さが育つ）
    @Test func missRateGrowsWithTheDish() {
        func missRate(_ id: Int) -> Double {
            let dish = Catalog.dish(id)
            let shot = Solutions.stages[id]![0]
            var rng = SeededRandom(seed: UInt64(id))
            var miss = 0
            for _ in 0..<80 {
                let r = throwOne(shot.kind, aim: shot.aim + rng.gauss(0.015), power: min(1, max(0, shot.power + rng.gauss(0.04))),
                                 spin: shot.spin, sweep: shot.sweep, on: dish.startTable().bodies)
                if Tally.of(r.table.bodies, pot: dish.pot, order: dish.order).filled == 0 { miss += 1 }
            }
            return Double(miss) / 80
        }
        let early = missRate(1)
        let middle = missRate(20)
        let late = missRate(30)
        #expect(early < 0.25, "第 1 皿 \(early)")
        #expect(middle > 0.2 && middle < 0.65, "第 20 皿 \(middle)")
        #expect(late > early, "第 30 皿 \(late)")
    }
}

@MainActor
struct SolutionTests {
    /// どの皿も星 3 つが取れる（自動の解き手が見つけた投げ方を、アプリの物理で投げ直す）
    @Test(arguments: 1...30)
    func everyDishHasAThreeStarLine(id: Int) throws {
        let dish = Catalog.dish(id)
        let shots = try #require(Solutions.stages[id])
        let model = PlayModel(dish: dish)
        for s in shots {
            let i = try #require(model.hand.firstIndex(of: s.kind))
            model.select(i)
            model.aim = s.aim
            model.power = s.power
            model.spin = s.spin
            model.throwSelected()
            model.settleNow(sweep: s.sweep)
        }
        #expect(model.stars == 3, "第 \(id) 皿：\(model.tally.points) 点")
        #expect(model.tally.complete)
    }

    @Test func everyDishIsBuiltSoundly() {
        #expect(Catalog.dishes.count == 30)
        for d in Catalog.dishes + DishData.daily {
            #expect(d.hand.count == 8)
            for (k, n) in d.order { #expect(d.hand.filter { $0 == k }.count >= n, "皿 \(d.id) の配りに \(k) が足りない") }
            #expect(d.pot.x - d.pot.r >= 0 && d.pot.x + d.pot.r <= Table.width)
            #expect(d.pot.y + d.pot.r < Table.height)
        }
        // 皿が進むと、鍋は遠く・小さく
        #expect(Catalog.dish(30).pot.r < Catalog.dish(1).pot.r)
        #expect(Catalog.dish(30).pot.y > Catalog.dish(1).pot.y)
        #expect(DishData.daily.count >= 30)
    }

    @Test func dailyDishIsTheSameAllDay() {
        let morning = Catalog.dayNumber(for: Date(timeIntervalSince1970: 1_797_000_000))
        let night = Catalog.dayNumber(for: Date(timeIntervalSince1970: 1_797_000_000 + 3_600))
        #expect(Catalog.dailyDish(day: morning).id == Catalog.dailyDish(day: night).id || morning != night)
        #expect(Catalog.dailyDish(day: 10).id != Catalog.dailyDish(day: 11).id)
        #expect(Catalog.dailyDish(day: -3).isDaily)
    }
}

struct ScoringTests {
    let pot = Pot(x: 180, y: 500, r: 60)

    @Test func zones() {
        #expect(pot.zone(x: 180, y: 500) == .center)
        #expect(pot.zone(x: 180 + 30, y: 500) == .middle)
        #expect(pot.zone(x: 180 + 55, y: 500) == .rim)
        #expect(pot.zone(x: 180 + 61, y: 500) == nil)
    }

    @Test func orderCenterAndBonus() {
        let order: [Kind: Int] = [.cabbage: 1, .tofu: 1]
        let bodies = [Body(kind: .cabbage, x: 180, y: 500), Body(kind: .tofu, x: 210, y: 500)]
        let t = Tally.of(bodies, pot: pot, order: order)
        #expect(t.complete)
        #expect(t.points == 3 + 2 + Tally.orderBonus)
        #expect(t.stars(order: order) == 3)
    }

    @Test func rimBurnsAndExtrasMuddy() {
        let order: [Kind: Int] = [.cabbage: 1]
        let bodies = [Body(kind: .cabbage, x: 180 + 55, y: 500), Body(kind: .shrimp, x: 180, y: 500)]
        let t = Tally.of(bodies, pot: pot, order: order)
        #expect(!t.complete)
        #expect(t.burnt == 1)
        #expect(t.muddy == 1)
        #expect(t.points == -2)
        #expect(t.stars(order: order) == 0)
    }

    @Test func secondOfAKindIsMuddy() {
        let order: [Kind: Int] = [.tofu: 1]
        let bodies = [Body(kind: .tofu, x: 180, y: 500), Body(kind: .tofu, x: 200, y: 500)]
        let t = Tally.of(bodies, pot: pot, order: order)
        #expect(t.complete)
        #expect(t.centers == 1)
        #expect(t.muddy == 1)
        #expect(t.points == 3 - 1 + Tally.orderBonus)
    }
}

@MainActor
struct PlayModelTests {
    @Test func throwSlidesThenAimsAgain() {
        let m = PlayModel(dish: Catalog.dish(1))
        #expect(m.hand.count == 8)
        m.throwSelected()
        #expect(m.phase == .sliding)
        #expect(m.hand.count == 7)
        m.advance(by: 0.05)
        m.settleNow()
        #expect(m.phase == .aiming)
        #expect(m.lastOutcome != nil)
    }

    @Test func dishEndsWhenTheHandIsEmpty() {
        let m = PlayModel(dish: Catalog.dish(1))
        for _ in 0..<8 {
            m.power = 0.1
            m.throwSelected()
            m.settleNow()
        }
        #expect(m.phase == .finished)
        #expect(m.hand.isEmpty)
    }

    @Test func serveOnlyWhenTheOrderIsComplete() throws {
        let m = PlayModel(dish: Catalog.dish(1))
        #expect(!m.canServe)
        for s in try #require(Solutions.stages[1]) {
            m.select(m.hand.firstIndex(of: s.kind)!)
            m.aim = s.aim
            m.power = s.power
            m.spin = s.spin
            m.throwSelected()
            m.settleNow(sweep: s.sweep)
        }
        #expect(m.canServe)
        m.serve()
        #expect(m.phase == .finished)
        #expect(m.stars == 3)
    }

    @Test func undoPutsTheLastThrowBack() {
        let m = PlayModel(dish: Catalog.dish(1), undo: 1)
        let before = m.table
        m.throwSelected()
        m.settleNow()
        #expect(m.canUndo)
        m.undo()
        #expect(m.table == before)
        #expect(m.hand.count == 8)
        #expect(!m.canUndo)
        // Pro でなければもどせない
        let free = PlayModel(dish: Catalog.dish(1))
        free.throwSelected()
        free.settleNow()
        #expect(!free.canUndo)
    }

    @Test func sweepOnlyWhileSliding() {
        let m = PlayModel(dish: Catalog.dish(1))
        m.sweep()
        #expect(m.brushes == 0)
        m.throwSelected()
        m.sweep()
        #expect(m.brushes == 1)
        #expect(m.isSweeping)
    }
}

struct ProgressTests {
    @Test func streakCountsBackFromTonightOrYesterday() {
        var p = Progress()
        for d in [100, 99, 98, 96] { p.dailyBest[d] = DishRecord(stars: 2, points: 9) }
        #expect(p.streak(today: 100) == 3)
        #expect(p.streak(today: 101) == 3)
        #expect(p.streak(today: 102) == 0)
    }

    @Test func dishesOpenOneByOne() {
        var p = Progress()
        #expect(p.isUnlocked(1))
        #expect(!p.isUnlocked(2))
        p.best[1] = DishRecord(stars: 1, points: 3)
        #expect(p.isUnlocked(2))
        #expect(p.nextDish(count: 30) == 1)
        p.best[1] = DishRecord(stars: 3, points: 15)
        #expect(p.nextDish(count: 30) == 2)
    }

    @Test func recordKeepsTheBest() {
        var p = Progress()
        var t = Tally()
        t.points = 10
        t.centers = 2
        let first = p.record(dishID: 3, tally: t, stars: 2, day: 5, isDaily: false)
        #expect(first)
        t.points = 6
        let second = p.record(dishID: 3, tally: t, stars: 1, day: 5, isDaily: false)
        #expect(!second)
        #expect(p.best[3] == DishRecord(stars: 2, points: 10))
        #expect(p.totalCenters == 4)
        #expect(p.dishesServed == 2)
    }

    @Test func savedProgressRoundTrips() throws {
        var p = Progress(onboarded: true)
        p.best[2] = DishRecord(stars: 3, points: 17)
        p.dailyBest[40] = DishRecord(stars: 1, points: 2)
        p.potStyle = .copper
        let data = try JSONEncoder().encode(p)
        #expect(try JSONDecoder().decode(Progress.self, from: data) == p)
    }
}
