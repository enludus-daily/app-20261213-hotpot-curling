import Foundation
import Observation
import SwiftUI

/// 起動引数（UI テスト・撮影・デモ）
struct LaunchOptions: Sendable {
    let uiTestFresh: Bool
    let screenshotScene: String?
    let demo: Bool

    static var current: LaunchOptions {
        let args = ProcessInfo.processInfo.arguments
        let scene = UserDefaults.standard.string(forKey: "screenshotScene")
        return LaunchOptions(uiTestFresh: args.contains("-uiTestFresh"),
                             screenshotScene: (scene?.isEmpty ?? true) ? nil : scene,
                             demo: args.contains("-demo"))
    }

    /// 保存されたデータを読まず・書かない
    var isEphemeral: Bool { uiTestFresh || screenshotScene != nil || demo }
    /// 動きと音を止める
    var calm: Bool { uiTestFresh || screenshotScene != nil }
    /// 撮影の名前の _ja：日本語で開く（印の無い名前はシミュレータの言語＝英語で撮られる）
    var japaneseScene: Bool { screenshotScene?.hasSuffix("_ja") ?? false }
    var sceneName: String? {
        guard let s = screenshotScene else { return nil }
        return s.hasSuffix("_ja") ? String(s.dropLast(3)) : s
    }
}

enum Route: Hashable {
    case play(Int)
    case pantry
}

@MainActor
@Observable
final class AppModel {
    static let progressKey = "hotpotcurling.progress.v1"
    static let settingsKey = "hotpotcurling.settings.v1"

    struct Settings: Codable, Equatable {
        var sound = true
        var haptics = true
        /// はじめの回転の向き
        var spinRight = true
    }

    let options: LaunchOptions
    var progress: Progress
    var settings: Settings { didSet { applySettings(); saveSettings() } }
    var path: [Route] = []
    var showOnboarding: Bool
    var showPaywall = false
    var showSettings = false
    let store: PurchaseStore
    /// 撮影で Pro の見た目を見せるときだけ true
    var previewPro = false

    var isPro: Bool { previewPro || store.entitlements.isPro }
    var potStyle: PotStyle { (progress.potStyle.isPro && !isPro) ? .donabe : progress.potStyle }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.enludus.daily.035" }
    static var proID: String { ProductID.pro(bundleID: bundleID) }

    init(options: LaunchOptions = .current) {
        self.options = options
        var loaded = Progress()
        var loadedSettings = Settings()
        if !options.isEphemeral {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Self.progressKey), let p = try? JSONDecoder().decode(Progress.self, from: data) {
                loaded = p
            }
            if let data = defaults.data(forKey: Self.settingsKey), let s = try? JSONDecoder().decode(Settings.self, from: data) {
                loadedSettings = s
            }
        }
        progress = loaded
        settings = loadedSettings
        showOnboarding = !loaded.onboarded && !options.isEphemeral
        store = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        applySettings()
    }

    var today: Int { Catalog.dayNumber(for: Date()) }
    var dailyDish: Dish { Catalog.dailyDish(day: today) }

    func canPlay(_ dish: Dish) -> Bool {
        if dish.isDaily { return true }
        return progress.isUnlocked(dish.id) && (!dish.isPro || isPro)
    }

    func open(_ dish: Dish) {
        if dish.isPro && !isPro {
            showPaywall = true
            return
        }
        guard canPlay(dish) else { return }
        path.append(.play(dish.id))
    }

    func finishOnboarding() {
        progress.onboarded = true
        showOnboarding = false
        save()
    }

    /// 1 皿を終えた（1 皿ごとに保存）。いちばん良い結果なら true
    @discardableResult
    func finish(_ model: PlayModel) -> Bool {
        let best = progress.record(dishID: model.dish.id, tally: model.tally, stars: model.stars, day: today, isDaily: model.dish.isDaily)
        save()
        return best
    }

    /// 無料の最後の皿（10）で星を取った日・今夜の一皿で星 3 の日に、1 度だけ Pro を見せる
    func offerProIfEarned(_ model: PlayModel) {
        guard !isPro, progress.paywallShownDay != today, !options.isEphemeral else { return }
        let earned = (model.dish.id == Dish.freeCount && model.stars >= 1) || (model.dish.isDaily && model.stars == 3)
        guard earned else { return }
        progress.paywallShownDay = today
        save()
        showPaywall = true
    }

    func nextDish(after dish: Dish) -> Dish? {
        guard !dish.isDaily, dish.id < Catalog.dishes.count else { return nil }
        return Catalog.dish(dish.id + 1)
    }

    func save() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: Self.progressKey)
    }

    private func saveSettings() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }

    private func applySettings() {
        let feel = Feel.shared
        feel.allowed = !options.calm
        feel.soundOn = settings.sound
        feel.hapticsOn = settings.haptics
    }
}
