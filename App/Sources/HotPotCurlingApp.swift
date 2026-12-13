import SwiftUI

@main
struct HotPotCurlingApp: App {
    @State private var app = AppModel()

    init() {
        // UI テスト（-uiTestFresh）では画面の切り替えの動きを止める（遅いシミュレータで「押せない」と誤って落ちないように）
        if ProcessInfo.processInfo.arguments.contains("-uiTestFresh") {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(\.locale, app.options.japaneseScene ? Locale(identifier: "ja_JP") : Locale.current)
                .preferredColorScheme(.dark)
                .tint(Theme.broth)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if app.options.demo {
                DemoPlayer()
            } else if let scene = app.options.sceneName {
                ScreenshotScene(name: scene)
            } else {
                NavigationStack(path: $app.path) {
                    HomeView()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .play(let id): PlayScreen(dishID: id).id(id)
                            case .pantry: PantryView()
                            }
                        }
                }
                .fullScreenCover(isPresented: $app.showOnboarding) {
                    OnboardingView()
                }
            }
        }
        .transaction { t in
            if app.options.calm { t.disablesAnimations = true }
        }
        .sheet(isPresented: $app.showPaywall) { PaywallView() }
        .sheet(isPresented: $app.showSettings) { SettingsView() }
        .task { await app.store.load() }
    }
}

/// 撮影とデモで使う、決まった投げ方（自動の解き手が見つけた第 11 皿の星 3 つ）
enum DemoShots {
    static let dishID = 11
    static let shots: [(kind: Kind, aim: Double, power: Double, spin: Double, sweep: Bool)] = [
        (.meatball, 0.0, 0.48, 1, false),
        (.meatball, 0.024999999999999967, 0.32, 1, true),
        (.shiitake, 0.024999999999999967, 0.44, -1, true),
        (.cabbage, 0.07499999999999996, 0.42, -1, false),
    ]
}

/// -demo：第 11 皿を人の操作なしで遊ぶ（YouTube の録画用。保存はしない）
struct DemoPlayer: View {
    @Environment(AppModel.self) private var app
    @State private var model = PlayModel(dish: Catalog.dish(DemoShots.dishID))

    var body: some View {
        NavigationStack { PlayView(model: model) }
            .task {
                try? await Task.sleep(for: .seconds(1.2))
                for shot in DemoShots.shots {
                    guard let i = model.hand.firstIndex(of: shot.kind) else { break }
                    model.select(i)
                    try? await Task.sleep(for: .seconds(0.4))
                    model.spin = shot.spin
                    // ねらいを少しずつ合わせる
                    let (a0, p0) = (model.aim, model.power)
                    for k in 1...12 {
                        model.aim = a0 + (shot.aim - a0) * Double(k) / 12
                        model.power = p0 + (shot.power - p0) * Double(k) / 12
                        try? await Task.sleep(for: .milliseconds(40))
                    }
                    model.autoSweep = shot.sweep
                    Feel.shared.play(.whoosh)
                    model.throwSelected()
                    while model.phase == .sliding {
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                    model.autoSweep = false
                    try? await Task.sleep(for: .seconds(0.9))
                }
                model.serve()
            }
    }
}

/// -screenshotScene <名前> で開く画面（CI の撮影）。名前の後ろの _ja は日本語で開く
struct ScreenshotScene: View {
    @Environment(AppModel.self) private var app
    let name: String
    @State private var model: PlayModel?
    @State private var ready = false

    var body: some View {
        Group {
            if ready { content } else { Theme.nightBackground().ignoresSafeArea() }
        }
        .task { prepare() }
    }

    @ViewBuilder
    private var content: some View {
        switch name {
        case "onboarding": OnboardingView(startPage: 0)
        case "onboarding2": OnboardingView(startPage: 1)
        case "onboarding3": OnboardingView(startPage: 2)
        case "paywall": PaywallView()
        case "settings": SettingsView()
        case "pantry": NavigationStack { PantryView() }
        case "demo": DemoPlayer()
        case "play", "aim", "slide", "result", "first":
            if let model { NavigationStack { PlayView(model: model) } }
        case "wide":
            if let model { WideFrame { NavigationStack { PlayView(model: model) } } }
        case "widehome":
            WideFrame { NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) } }
        default:
            NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) }
        }
    }

    private func prepare() {
        app.progress = name == "empty" || name == "first" ? Progress(onboarded: true) : SampleProgress.make(today: app.today)
        let dish = Catalog.dish(DemoShots.dishID)
        switch name {
        case "first":
            model = PlayModel(dish: Catalog.dish(1))
        case "play", "aim", "wide":
            let m = PlayModel(dish: dish)
            m.replay(Array(DemoShots.shots.prefix(2)))
            m.select(m.hand.firstIndex(of: .shiitake) ?? 0)
            m.aim = 0.06
            m.power = 0.47
            m.spin = -1
            model = m
        case "slide":
            let m = PlayModel(dish: dish)
            m.replay(Array(DemoShots.shots.prefix(2)))
            let s = DemoShots.shots[2]
            m.freezeMidThrow(kind: s.kind, aim: s.aim, power: s.power, spin: s.spin, seconds: 1.0)
            model = m
        case "result":
            let m = PlayModel(dish: dish)
            m.replay(DemoShots.shots)
            m.serve()
            model = m
        default:
            break
        }
        ready = true
    }
}

/// 撮影用の見本の記録
enum SampleProgress {
    static func make(today: Int) -> Progress {
        var p = Progress(onboarded: true)
        let stars = [3, 3, 2, 3, 3, 2, 3, 1, 3, 2, 3, 2]
        for (i, s) in stars.enumerated() {
            p.best[i + 1] = DishRecord(stars: s, points: 8 + s * 3)
        }
        for back in [0, 1, 2, 4, 5] {
            p.dailyBest[today - back] = DishRecord(stars: back == 0 ? 3 : 2, points: 14 - back)
        }
        p.totalCenters = 41
        p.dishesServed = 27
        return p
    }
}

/// 広い画面（iPhone Duo の内側）の並びを、普通の画面に縮めて撮る
struct WideFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: 900, height: 640)
            let scale = proxy.size.width / size.width
            content()
                .environment(\.horizontalSizeClass, .regular)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: size.height * scale, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .background(Theme.nightBackground().ignoresSafeArea())
    }
}
