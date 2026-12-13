import SwiftUI

/// 1 皿の結果（星・点・内訳と、次の一歩）。画面の下に固定
struct ResultPanel: View {
    @Environment(AppModel.self) private var app
    let model: PlayModel
    let isBest: Bool
    let retry: () -> Void
    @State private var shown = 0

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: k < shown ? "star.fill" : "star")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(k < shown ? Theme.brothLight : Theme.frost.opacity(0.5))
                            .scaleEffect(k < shown ? 1 : 0.8)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("星 \(model.stars)"))
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(model.tally.points) / \(model.dish.maxScore)")
                        .font(Theme.number(28))
                        .foregroundStyle(Theme.rice)
                    if isBest {
                        Text("いちばん良い記録")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.brothLight)
                    }
                }
            }
            Text(verdict)
                .font(Theme.heading(19))
                .foregroundStyle(Theme.rice)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                chip("煮えごろ", value: model.tally.centers, color: Theme.brothLight)
                chip("こげ", value: model.tally.burnt, color: Theme.danger)
                chip("にごり", value: model.tally.muddy, color: Theme.frost)
                chip("投げた", value: model.throwCount, color: Theme.rice)
            }
            HStack(spacing: 10) {
                Button(action: retry) {
                    Label("もう一度", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(BrothButtonStyle(prominent: model.stars < 2 || next == nil))
                .accessibilityIdentifier("main.retry")
                if let next {
                    Button {
                        if !app.path.isEmpty { app.path.removeLast() }
                        app.open(next)
                    } label: {
                        Label("次の皿", systemImage: "arrow.right")
                    }
                    .buttonStyle(BrothButtonStyle(prominent: model.stars >= 2))
                    .accessibilityIdentifier("main.next")
                } else {
                    Button {
                        if !app.path.isEmpty { app.path.removeLast() }
                    } label: {
                        Label("卓にもどる", systemImage: "house")
                    }
                    .buttonStyle(BrothButtonStyle(prominent: model.stars >= 2))
                    .accessibilityIdentifier("main.home")
                }
            }
        }
        .padding(16)
        .icePlate(radius: Theme.radiusL)
        .task {
            if app.options.calm {
                shown = model.stars
                return
            }
            for k in 0..<model.stars {
                try? await Task.sleep(for: .milliseconds(380 + k * 260))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { shown = k + 1 }
            }
        }
    }

    private var next: Dish? {
        guard model.stars >= 1 else { return nil }
        return app.nextDish(after: model.dish)
    }

    private var verdict: LocalizedStringKey {
        switch model.stars {
        case 3: "注文どおり、まんなかで煮えた。おみごと"
        case 2: "注文どおり。あとはまんなかに寄せたい"
        case 1: "あと少し。注文の具がたりない"
        default: "鍋がさみしい。強さを見直そう"
        }
    }

    private func chip(_ title: LocalizedStringKey, value: Int, color: Color) -> some View {
        VStack(spacing: 0) {
            Text("\(value)")
                .font(Theme.number(20))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.frost)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.night.opacity(0.5)))
    }
}
