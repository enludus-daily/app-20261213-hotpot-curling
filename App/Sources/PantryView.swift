import SwiftUI

/// 具の手ざわり（重さ・止まりやすさ・曲がりやすさを、目盛りで見せる）
struct PantryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button {
                            if !app.path.isEmpty { app.path.removeLast() }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.headline)
                                .foregroundStyle(Theme.rice)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Theme.panelHigh))
                        }
                        .accessibilityLabel(Text("もどる"))
                        Text("具の手ざわり")
                            .font(Theme.title(28))
                            .foregroundStyle(Theme.rice)
                    }
                    Text("同じ強さでも、具ごとに止まる所が違う。何を何投目に使うかが考えどころ。")
                        .font(Theme.body)
                        .foregroundStyle(Theme.frost)
                    ForEach(Kind.allCases, id: \.self) { kind in
                        row(kind)
                    }
                }
                .padding(16)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func row(_ kind: Kind) -> some View {
        HStack(alignment: .top, spacing: 12) {
            KindIcon(kind: kind, size: 54)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Theme.ice))
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: kind.name(japanese: locale.isJapanese))
                    .font(Theme.heading(20))
                    .foregroundStyle(Theme.rice)
                Text(verbatim: locale.isJapanese ? kind.noteJA : kind.noteEN)
                    .font(Theme.body)
                    .foregroundStyle(Theme.frost)
                meter("重さ", value: (kind.mass - 0.6) / 1.1)
                meter("すべり", value: (100 - kind.friction) / 55)
                meter("曲がり", value: kind.curl / 1.4)
            }
        }
        .padding(14)
        .icePlate(radius: Theme.radiusM)
    }

    private func meter(_ title: LocalizedStringKey, value: Double) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Theme.caption)
                .foregroundStyle(Theme.rice)
                .frame(width: 64, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.night.opacity(0.7))
                    Capsule().fill(Theme.broth).frame(width: max(6, g.size.width * max(0, min(1, value))))
                }
            }
            .frame(height: 8)
        }
    }
}

/// はじめの案内（3 ページ）
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    var startPage = 0
    @State private var page = 0

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer(minLength: 8)
                illustration
                    .frame(maxWidth: 360, maxHeight: 340)
                VStack(spacing: 10) {
                    Text(title)
                        .font(Theme.title(30))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(Theme.rice)
                        .multilineTextAlignment(.center)
                    Text(detail)
                        .font(Theme.body)
                        .foregroundStyle(Theme.frost)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { k in
                        Capsule().fill(k == page ? Theme.broth : Theme.frost.opacity(0.35))
                            .frame(width: k == page ? 22 : 8, height: 8)
                    }
                }
                Spacer(minLength: 8)
            }
            .frame(maxWidth: 560)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                if page < 2 {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { page += 1 }
                    Feel.shared.tick()
                } else {
                    app.finishOnboarding()
                }
            } label: {
                Text(page < 2 ? L("次へ") : L("最初の皿をはじく"))
            }
            .buttonStyle(BrothButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
            .accessibilityIdentifier("main.onboarding.next")
        }
        .onAppear { page = startPage }
    }

    private var title: LocalizedStringKey {
        switch page {
        case 0: "具をすべらせて、鍋へ"
        case 1: "なぞって、はじいて、みがく"
        default: "注文どおり、まんなかで"
        }
    }

    private var detail: LocalizedStringKey {
        switch page {
        case 0: "氷の卓の奥に土鍋がある。白菜・豆腐・肉だんご…手前からはじいて、鍋の中に止めよう。"
        case 1: "上になぞると強く、横になぞると向きが変わる。すべっている間に叩くと氷がみがかれて、少し伸びて曲がりにくくなる。"
        default: "まんなかは煮えごろで 3 点。ふちはこげて減点。注文にない具はにごる。じゃまな具は、はじき出そう。"
        }
    }

    private var illustration: some View {
        Canvas { ctx, size in
            let s = size.width / 360
            let rect = CGRect(x: 20 * s, y: 0, width: 320 * s, height: size.height)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 18 * s), with: .linearGradient(Gradient(colors: [Theme.iceDeep, Theme.ice]),
                                                                                         startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let pot = CGPoint(x: size.width / 2, y: size.height * 0.3)
            Art.drawPot(in: &ctx, at: pot, r: 62 * s, style: .donabe, glow: page == 2 ? 0.8 : 0)
            Art.drawSteam(in: &ctx, at: pot, r: 62 * s, phase: 1.2)
            switch page {
            case 0:
                Art.draw(.cabbage, in: &ctx, at: CGPoint(x: pot.x - 14 * s, y: pot.y + 8 * s), r: 15 * s)
                Art.draw(.tofu, in: &ctx, at: CGPoint(x: pot.x + 22 * s, y: pot.y - 16 * s), r: 14 * s)
                Art.draw(.meatball, in: &ctx, at: CGPoint(x: size.width / 2, y: size.height * 0.86), r: 15 * s)
            case 1:
                let start = CGPoint(x: size.width / 2, y: size.height * 0.88)
                ctx.stroke(Path { p in
                    p.move(to: start)
                    p.addQuadCurve(to: CGPoint(x: pot.x + 6 * s, y: pot.y + 20 * s), control: CGPoint(x: start.x - 60 * s, y: size.height * 0.55))
                }, with: .color(Theme.iceLine), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 8]))
                Art.draw(.shrimp, in: &ctx, at: CGPoint(x: start.x - 40 * s, y: size.height * 0.62), r: 15 * s, angle: 0.6)
                for k in [-1.0, 1.0] {
                    ctx.stroke(Path { p in
                        p.move(to: CGPoint(x: start.x - 52 * s + k * 5, y: size.height * 0.55))
                        p.addLine(to: CGPoint(x: start.x - 28 * s + k * 5, y: size.height * 0.55))
                    }, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }
            default:
                Art.draw(.cabbage, in: &ctx, at: pot, r: 15 * s)
                Art.draw(.shiitake, in: &ctx, at: CGPoint(x: pot.x + 52 * s, y: pot.y + 22 * s), r: 14 * s)
                Art.draw(.leek, in: &ctx, at: CGPoint(x: pot.x - 92 * s, y: pot.y + 40 * s), r: 12 * s)
                Art.drawChunk(in: &ctx, at: CGPoint(x: pot.x - 40 * s, y: size.height * 0.68), r: 18 * s)
            }
        }
        .aspectRatio(360 / 340, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
