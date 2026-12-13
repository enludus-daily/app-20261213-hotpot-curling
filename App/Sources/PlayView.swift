import SwiftUI

struct PlayScreen: View {
    @Environment(AppModel.self) private var app
    let dishID: Int
    @State private var model: PlayModel?

    var body: some View {
        Group {
            if let model { PlayView(model: model) } else { Theme.nightBackground().ignoresSafeArea() }
        }
        .task {
            if model == nil { model = PlayModel(dish: Catalog.dish(dishID), undo: app.isPro ? 1 : 0) }
        }
    }
}

struct PlayView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.locale) private var locale
    @State var model: PlayModel
    @State private var toast: ThrowOutcome?
    @State private var resultBest = false
    @State private var shake = 0.0

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 10) {
                        header
                        board
                    }
                    VStack(spacing: 14) {
                        OrderTicket(model: model)
                        Spacer(minLength: 0)
                        if model.phase == .finished { ResultPanel(model: model, isBest: resultBest, retry: retry) } else { controls }
                    }
                    .frame(width: 340)
                }
                .padding(20)
            } else {
                VStack(spacing: 8) {
                    header
                    OrderTicket(model: model)
                        .padding(.horizontal, 14)
                    board
                }
                .padding(.top, 4)
                .safeAreaInset(edge: .bottom) {
                    Group {
                        if model.phase == .finished { ResultPanel(model: model, isBest: resultBest, retry: retry) } else { controls }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: model.throwID) { await run() }
        .onChange(of: model.clacks) { _, _ in
            Feel.shared.play(.clack, volume: Float(min(1, model.lastClack / 160)))
            Feel.shared.impact(model.lastClack > 90 ? .heavy : .medium, intensity: model.lastClack / 160)
        }
        .onChange(of: model.brushes) { _, _ in
            Feel.shared.play(.brush, volume: 0.6)
            Feel.shared.impact(.soft, intensity: 0.4)
        }
        .onChange(of: model.lastOutcome) { _, outcome in
            guard let outcome else { return }
            feel(outcome)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { toast = outcome }
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.easeOut(duration: 0.3)) { if toast == outcome { toast = nil } }
            }
        }
        .onChange(of: model.phase) { _, phase in
            guard phase == .finished else { return }
            resultBest = app.finish(model)
            Task {
                for k in 0..<model.stars {
                    try? await Task.sleep(for: .milliseconds(380 + k * 260))
                    Feel.shared.play(.chime, volume: 0.5 + Float(k) * 0.2)
                    Feel.shared.impact(.rigid, intensity: 0.6 + Double(k) * 0.2)
                }
                if model.stars == 3 { Feel.shared.notify(.success) }
                try? await Task.sleep(for: .seconds(1.6))
                app.offerProIfEarned(model)
            }
        }
    }

    private var board: some View {
        BoardView(model: model)
            .overlay {
                if model.dish.id == 1 && model.throwCount == 0 && model.phase == .aiming && !app.options.calm {
                    DragHint()
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .top) {
                if let toast {
                    ToastBadge(outcome: toast, run: model.centerRun)
                        .padding(.top, 70)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .offset(x: shake)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                if !app.path.isEmpty { app.path.removeLast() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(Theme.rice)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.panelHigh))
            }
            .accessibilityLabel(Text("もどる"))
            .accessibilityIdentifier("play.back")
            VStack(alignment: .leading, spacing: 0) {
                Text(model.dish.isDaily ? L("今夜の一皿") : L("第 \(model.dish.id) 皿"))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.brothLight)
                Text(model.dish.name(japanese: locale.isJapanese))
                    .font(Theme.heading(21))
                    .foregroundStyle(Theme.rice)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(model.tally.points)")
                    .font(Theme.number(30))
                    .foregroundStyle(Theme.brothLight)
                    .contentTransition(.numericText())
                Text("点")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.frost)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 14)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HandTray(model: model)
            HStack(spacing: 10) {
                Button {
                    model.spin = -model.spin
                    Feel.shared.tick()
                } label: {
                    VStack(spacing: 0) {
                        Image(systemName: model.spin > 0 ? "arrow.clockwise" : "arrow.counterclockwise")
                            .font(.system(size: 20, weight: .bold))
                        Text(model.spin > 0 ? L("右回り") : L("左回り"))
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(Theme.rice)
                    .frame(width: 66, height: 54)
                    .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.panelHigh))
                }
                .disabled(model.phase != .aiming)
                .accessibilityIdentifier("main.spin")
                if model.phase == .sliding {
                    Button {
                        model.sweep()
                    } label: {
                        Label("みがく（連打）", systemImage: "wind")
                    }
                    .buttonStyle(BrothButtonStyle(prominent: false))
                    .accessibilityIdentifier("main.sweep")
                } else {
                    Button {
                        Feel.shared.play(.whoosh)
                        Feel.shared.impact(.medium)
                        model.throwSelected()
                    } label: {
                        Label("はじく", systemImage: "hand.point.up.left.fill")
                    }
                    .buttonStyle(BrothButtonStyle())
                    .accessibilityIdentifier("main.throw")
                }
                if model.canServe {
                    Button {
                        model.serve()
                    } label: {
                        VStack(spacing: 0) {
                            Image(systemName: "checkmark.seal.fill").font(.system(size: 20, weight: .bold))
                            Text("盛りつけ").font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(Theme.ink)
                        .frame(width: 74, height: 54)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.good))
                    }
                    .accessibilityIdentifier("main.serve")
                } else if model.canUndo {
                    Button {
                        model.undo()
                        Feel.shared.impact(.light)
                    } label: {
                        VStack(spacing: 0) {
                            Image(systemName: "arrow.uturn.backward").font(.system(size: 20, weight: .bold))
                            Text("1 投もどす").font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(Theme.rice)
                        .frame(width: 74, height: 54)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.panelHigh))
                    }
                    .accessibilityIdentifier("play.undo")
                }
            }
            Text(model.phase == .sliding ? L("すべっている間、卓を叩いても みがける") : L("卓を上になぞると強く、横になぞると向きが変わる"))
                .font(Theme.caption)
                .foregroundStyle(Theme.frost)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func run() async {
        // 撮影ではすべる途中の絵を止めたままにする
        guard model.phase == .sliding, app.options.screenshotScene == nil else { return }
        var last = Date()
        while model.phase == .sliding && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16))
            let now = Date()
            model.advance(by: now.timeIntervalSince(last))
            last = now
        }
    }

    private func retry() {
        let fresh = PlayModel(dish: model.dish, undo: app.isPro ? 1 : 0)
        fresh.spin = model.spin
        model = fresh
        toast = nil
        resultBest = false
    }

    private func feel(_ o: ThrowOutcome) {
        let f = Feel.shared
        switch o {
        case .center:
            f.play(.simmer)
            f.notify(.success)
        case .middle:
            f.play(.plop)
            f.impact(.light)
        case .rim:
            f.play(.sizzle)
            f.notify(.warning)
            wobble()
        case .short, .long:
            f.impact(.soft, intensity: 0.5)
        case .fell:
            f.play(.drop)
            f.notify(.error)
            wobble()
        case .knockedOut:
            f.play(.clack)
            f.impact(.heavy)
        }
    }

    private func wobble() {
        guard !app.options.calm else { return }
        Task {
            for x in [8.0, -6, 4, -2, 0] {
                withAnimation(.easeInOut(duration: 0.05)) { shake = x }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
}

/// 1 投の結果の札
struct ToastBadge: View {
    let outcome: ThrowOutcome
    let run: Int

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(Theme.title(30))
                .foregroundStyle(color)
            if outcome == .center && run >= 2 {
                Text("\(run) 投つづけて煮えごろ")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.rice)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.night.opacity(0.85)))
        .overlay(Capsule().strokeBorder(color.opacity(0.7), lineWidth: 1.5))
    }

    private var title: LocalizedStringKey {
        switch outcome {
        case .center: "煮えごろ！"
        case .middle: "よく煮える"
        case .rim: "ふちでこげた"
        case .short: "とどかない"
        case .long: "行きすぎ"
        case .fell: "卓から落ちた"
        case .knockedOut(let n): "\(n) つはじき出した"
        }
    }

    private var color: Color {
        switch outcome {
        case .center: Theme.brothLight
        case .middle: Theme.broth
        case .rim, .fell: Theme.danger
        case .short, .long: Theme.frost
        case .knockedOut: Theme.good
        }
    }
}

/// 注文の伝票（何をいくつ。入ったら印）
struct OrderTicket: View {
    @Environment(\.locale) private var locale
    let model: PlayModel

    var body: some View {
        HStack(spacing: 10) {
            Text("注文")
                .font(Theme.heading(15))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.broth))
            ForEach(model.dish.orderList, id: \.kind) { item in
                let missing = model.tally.missing[item.kind] ?? 0
                let done = item.count - missing
                HStack(spacing: 3) {
                    KindIcon(kind: item.kind, size: 26)
                    Text("\(done)/\(item.count)")
                        .font(Theme.number(15))
                        .foregroundStyle(missing == 0 ? Theme.good : Theme.rice)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(item.kind.name(japanese: locale.isJapanese)) \(done)/\(item.count)"))
            }
            Spacer(minLength: 0)
            if model.tally.complete {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .icePlate(radius: Theme.radiusS)
    }
}

/// 手元の具（8 つ）。選んではじく
struct HandTray: View {
    @Environment(\.locale) private var locale
    let model: PlayModel

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(model.hand.enumerated()), id: \.offset) { i, kind in
                Button {
                    model.select(i)
                    Feel.shared.tick()
                } label: {
                    KindIcon(kind: kind, size: 30)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(i == model.selected ? Theme.brothLight.opacity(0.9) : Theme.panelHigh))
                        .overlay(Circle().strokeBorder(model.dish.order[kind] != nil ? Theme.broth : Theme.frost.opacity(0.3), lineWidth: 1.5))
                        .scaleEffect(i == model.selected ? 1.08 : 1)
                }
                .accessibilityLabel(Text(verbatim: kind.name(japanese: locale.isJapanese)))
                .accessibilityIdentifier("hand.\(i)")
            }
            ForEach(0..<max(0, 8 - model.hand.count), id: \.self) { _ in
                Circle().strokeBorder(Theme.frost.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: 38, height: 38)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: model.hand)
        .disabled(model.phase != .aiming)
        .frame(maxWidth: .infinity)
    }
}

/// 第 1 皿の最初の 1 投だけ：指が卓を上になぞってみせる（動く見本）
struct DragHint: View {
    @State private var up = false

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.rice)
                .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                .offset(y: up ? -70 : 30)
                .opacity(up ? 0.2 : 1)
            Text("上になぞると強く、横になぞると向きが変わる")
                .font(Theme.caption)
                .foregroundStyle(Theme.rice)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Theme.night.opacity(0.85)))
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 40)
        .task {
            while !Task.isCancelled {
                up = false
                try? await Task.sleep(for: .milliseconds(250))
                withAnimation(.easeInOut(duration: 1.1)) { up = true }
                try? await Task.sleep(for: .milliseconds(1_500))
            }
        }
    }
}
