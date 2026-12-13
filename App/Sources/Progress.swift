import Foundation

/// 1 皿のいちばん良い結果
struct DishRecord: Codable, Equatable, Sendable {
    var stars: Int
    var points: Int
}

/// 端末の中だけに残す記録（UserDefaults）。1 皿を終えたときだけ保存する
struct Progress: Codable, Equatable, Sendable {
    var onboarded = false
    var best: [Int: DishRecord] = [:]
    /// 今夜の一皿：日 → いちばん良い結果
    var dailyBest: [Int: DishRecord] = [:]
    var paywallShownDay: Int?
    var potStyle: PotStyle = .donabe
    /// いままでの「煮えごろ」（まんなかに止めた数）
    var totalCenters = 0
    var dishesServed = 0

    var totalStars: Int { best.values.reduce(0) { $0 + $1.stars } }

    func stars(_ id: Int) -> Int { best[id]?.stars ?? 0 }

    /// 遊べるか：前の皿で星を 1 つ以上
    func isUnlocked(_ id: Int) -> Bool { id <= 1 || stars(id - 1) >= 1 }

    /// 次に遊ぶ皿（星 3 にしていない最初の、開いている皿）
    func nextDish(count: Int) -> Int {
        for id in 1...count where isUnlocked(id) && stars(id) < 3 { return id }
        return count
    }

    /// 今夜の一皿を続けた日数（今日か昨日まで続いていれば数える）
    func streak(today: Int) -> Int {
        var day = dailyBest[today] != nil ? today : today - 1
        var n = 0
        while dailyBest[day] != nil {
            n += 1
            day -= 1
        }
        return n
    }

    /// 1 皿の結果を入れる。いちばん良い結果を更新したら true
    @discardableResult
    mutating func record(dishID: Int, tally: Tally, stars: Int, day: Int, isDaily: Bool) -> Bool {
        dishesServed += 1
        totalCenters += tally.centers
        let rec = DishRecord(stars: stars, points: tally.points)
        if isDaily {
            let old = dailyBest[day]
            if old == nil || rec.points > old!.points {
                dailyBest[day] = rec
                return true
            }
            return false
        }
        let old = best[dishID]
        if old == nil || rec.stars > old!.stars || (rec.stars == old!.stars && rec.points > old!.points) {
            best[dishID] = DishRecord(stars: max(rec.stars, old?.stars ?? 0), points: max(rec.points, old?.points ?? Int.min))
            return true
        }
        return false
    }
}
