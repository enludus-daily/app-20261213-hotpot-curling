import Foundation
import Observation

/// 1 投の結果（その投げた具がどこで止まったか）
enum ThrowOutcome: Equatable, Sendable {
    case center, middle, rim, short, long, fell, knockedOut(Int)
}

/// 1 皿を遊ぶ（画面から切り離して、テストできる形にする）
@MainActor
@Observable
final class PlayModel {
    enum Phase: Equatable { case aiming, sliding, finished }

    let dish: Dish
    private(set) var table: Table
    private(set) var hand: [Kind]
    var selected = 0
    /// 向き（-0.3〜0.3）と強さ（0〜1）、回転（-1 か +1）
    var aim = 0.0
    var power = 0.42
    var spin = 1.0
    private(set) var phase: Phase = .aiming
    private(set) var tally: Tally
    private(set) var lastOutcome: ThrowOutcome?
    /// まんなかが何投続いたか
    private(set) var centerRun = 0
    private(set) var throwCount = 0
    /// 投げるたびに増える（動きの合図）
    private(set) var throwID = 0
    /// 手応えの合図（数が増えたら鳴らす）
    private(set) var clacks = 0
    private(set) var lastClack = 0.0
    private(set) var brushes = 0
    /// みがいている（表の時間で、ここまで）
    private(set) var sweepUntil = 0.0
    var isSweeping: Bool { phase == .sliding && (autoSweep || table.time < sweepUntil) }
    /// デモ：すべる間ずっとみがく
    var autoSweep = false
    /// 1 投もどす（Pro・1 皿に 1 回）
    private(set) var undoLeft: Int
    private var snapshot: (table: Table, hand: [Kind], tally: Tally, centerRun: Int, throwCount: Int)?
    private var accumulator = 0.0
    private var knockedBefore = 0

    init(dish: Dish, undo: Int = 0) {
        self.dish = dish
        let start = dish.startTable()
        table = start
        hand = dish.hand
        undoLeft = undo
        tally = Tally.of(start.bodies, pot: dish.pot, order: dish.order)
    }

    var selectedKind: Kind? { hand.indices.contains(selected) ? hand[selected] : nil }
    var stars: Int { tally.stars(order: dish.order) }
    var canServe: Bool { phase == .aiming && tally.complete && throwCount > 0 }
    var canUndo: Bool { phase == .aiming && undoLeft > 0 && snapshot != nil }

    func select(_ index: Int) {
        guard phase == .aiming, hand.indices.contains(index) else { return }
        selected = index
    }

    /// 投げる
    func throwSelected() {
        guard phase == .aiming, let kind = selectedKind else { return }
        snapshot = (table, hand, tally, centerRun, throwCount)
        hand.remove(at: selected)
        selected = min(selected, max(0, hand.count - 1))
        knockedBefore = inPotCount()
        table.launch(kind, aim: aim, power: power, spin: spin)
        phase = .sliding
        throwCount += 1
        throwID += 1
        sweepUntil = 0
        accumulator = 0
        lastOutcome = nil
    }

    /// みがく（すべっている間に連打。1 回で 0.3 秒）
    func sweep() {
        guard phase == .sliding else { return }
        sweepUntil = max(sweepUntil, table.time) + 0.3
        brushes += 1
    }

    /// 経った時間ぶん進める（画面の 1 こま）
    func advance(by seconds: Double) {
        guard phase == .sliding else { return }
        accumulator += min(seconds, 0.1)
        while accumulator >= Table.dt && phase == .sliding {
            accumulator -= Table.dt
            stepOnce()
        }
    }

    /// 止まるまで一気に進める（撮影・テスト）
    func settleNow(sweep: Bool = false) {
        while phase == .sliding {
            if sweep { sweepUntil = table.time + 1 }
            stepOnce()
        }
    }

    private func stepOnce() {
        let events = table.step(sweeping: isSweeping)
        for e in events {
            if case .clack(let s) = e, s > 8 {
                clacks += 1
                lastClack = s
            }
        }
        if !table.isMoving || table.time >= Table.maxTime {
            finishThrow()
        }
    }

    private func inPotCount() -> Int {
        table.bodies.filter { $0.kind != nil && $0.alive && dish.pot.zone(x: $0.x, y: $0.y) != nil }.count
    }

    private func finishThrow() {
        let thrownBody = table.thrown.map { table.bodies[$0] }
        let beforeIn = knockedBefore
        table.stopAll()
        tally = Tally.of(table.bodies, pot: dish.pot, order: dish.order)
        let afterIn = inPotCount()
        if let b = thrownBody {
            if !b.alive {
                lastOutcome = .fell
            } else if let z = dish.pot.zone(x: b.x, y: b.y) {
                switch z {
                case .center: lastOutcome = .center
                case .middle: lastOutcome = .middle
                case .rim: lastOutcome = .rim
                }
            } else {
                lastOutcome = b.y < dish.pot.y ? .short : .long
            }
            // はじき出した数（投げた具は数えない）
            let thrownIn = lastOutcome == .center || lastOutcome == .middle || lastOutcome == .rim ? 1 : 0
            let out = beforeIn - (afterIn - thrownIn)
            if out > 0, lastOutcome != .center { lastOutcome = .knockedOut(out) }
        }
        centerRun = lastOutcome == .center ? centerRun + 1 : 0
        phase = hand.isEmpty ? .finished : .aiming
    }

    /// 盛りつける（注文がそろったら、残りを投げずに終える）
    func serve() {
        guard canServe else { return }
        phase = .finished
    }

    /// 1 投もどす
    func undo() {
        guard canUndo, let s = snapshot else { return }
        table = s.table
        hand = s.hand
        tally = s.tally
        centerRun = s.centerRun
        throwCount = s.throwCount
        selected = 0
        undoLeft -= 1
        snapshot = nil
        lastOutcome = nil
    }

    /// 撮影用：決まった投げ方で進める
    func replay(_ shots: [(kind: Kind, aim: Double, power: Double, spin: Double, sweep: Bool)]) {
        for s in shots {
            guard phase == .aiming, let i = hand.firstIndex(of: s.kind) else { break }
            selected = i
            aim = s.aim
            power = s.power
            spin = s.spin
            throwSelected()
            settleNow(sweep: s.sweep)
        }
    }

    /// 撮影用：すべっている途中で止めた絵
    func freezeMidThrow(kind: Kind, aim: Double, power: Double, spin: Double, seconds: Double) {
        guard let i = hand.firstIndex(of: kind) else { return }
        selected = i
        self.aim = aim
        self.power = power
        self.spin = spin
        throwSelected()
        sweepUntil = seconds
        for _ in 0..<Int(seconds / Table.dt) where phase == .sliding { stepOnce() }
    }
}
