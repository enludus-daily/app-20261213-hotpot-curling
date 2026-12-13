import Foundation

/// 1 皿（ステージ）。鍋の位置・注文・配られる 8 つの具・卓の上のじゃまもの
struct Dish: Identifiable, Equatable, Sendable {
    let id: Int
    let nameJA: String
    let nameEN: String
    let pot: Pot
    let order: [Kind: Int]
    let hand: [Kind]
    /// はじめから卓にある具（鍋の中のじゃまな具・手前の壁）
    let strays: [(kind: Kind, x: Double, y: Double)]
    /// 動かない氷のかたまり
    let chunks: [(x: Double, y: Double, r: Double)]

    static func == (a: Dish, b: Dish) -> Bool { a.id == b.id }

    /// 無料で遊べるのは 10 皿まで（今夜の一皿はいつも無料）
    static let freeCount = 10
    var isPro: Bool { id > Self.freeCount && id < Catalog.dailyBase }
    var isDaily: Bool { id >= Catalog.dailyBase }
    var orderCount: Int { order.values.reduce(0, +) }
    var maxScore: Int { Tally.maxScore(order: order) }

    /// 注文の並び（見せる順）
    var orderList: [(kind: Kind, count: Int)] {
        Kind.allCases.compactMap { k in order[k].map { (k, $0) } }
    }

    func startTable() -> Table {
        var bodies = strays.map { Body(kind: $0.kind, x: $0.x, y: $0.y) }
        bodies += chunks.map { Body(chunkAt: $0.x, $0.y, radius: $0.r) }
        return Table(bodies: bodies)
    }

    func name(japanese: Bool) -> String { japanese ? nameJA : nameEN }
}

enum Catalog {
    /// 今夜の一皿の id は 1000 から
    static let dailyBase = 1000
    static var dishes: [Dish] { DishData.dishes }

    static func dish(_ id: Int) -> Dish {
        if id >= dailyBase {
            let all = DishData.daily
            return all[(id - dailyBase) % all.count]
        }
        return dishes[max(0, min(dishes.count - 1, id - 1))]
    }

    /// 2026-01-01 からの日数（端末の暦で、その日の 0 時）
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        var c = DateComponents()
        c.year = 2026
        c.month = 1
        c.day = 1
        let origin = calendar.date(from: c) ?? Date(timeIntervalSince1970: 1_767_225_600)
        let from = calendar.startOfDay(for: origin)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// 今夜の一皿：同じ日は同じ鍋・同じ配り
    static func dailyDish(day: Int) -> Dish {
        let all = DishData.daily
        let i = ((day % all.count) + all.count) % all.count
        return all[i]
    }
}

extension Kind {
    var nameJA: String {
        switch self {
        case .cabbage: "白菜"
        case .tofu: "豆腐"
        case .meatball: "肉だんご"
        case .shrimp: "えび"
        case .shiitake: "しいたけ"
        case .leek: "ねぎ"
        case .mochi: "もち"
        }
    }

    var nameEN: String {
        switch self {
        case .cabbage: "Cabbage"
        case .tofu: "Tofu"
        case .meatball: "Meatball"
        case .shrimp: "Shrimp"
        case .shiitake: "Shiitake"
        case .leek: "Leek"
        case .mochi: "Mochi"
        }
    }

    func name(japanese: Bool) -> String { japanese ? nameJA : nameEN }

    /// 手ざわりの説明（図鑑・案内）
    var noteJA: String {
        switch self {
        case .cabbage: "ふつう。まっすぐ素直にすべる"
        case .tofu: "軽くて、すぐ止まる。押されると飛ぶ"
        case .meatball: "重い。当てると相手を押し出す"
        case .shrimp: "よく曲がる。回転の向きに大きくそれる"
        case .shiitake: "少し曲がり、やや止まりやすい"
        case .leek: "よくすべる。遠くまで行く"
        case .mochi: "ねばって、すぐ止まる。少し重い"
        }
    }

    var noteEN: String {
        switch self {
        case .cabbage: "Plain and steady. Slides straight."
        case .tofu: "Light and stops fast. Flies when hit."
        case .meatball: "Heavy. Knocks others out."
        case .shrimp: "Curls hard with its spin."
        case .shiitake: "Curls a bit, stops a bit early."
        case .leek: "Slippery. Travels far."
        case .mochi: "Sticky. Stops fast, a little heavy."
        }
    }
}
