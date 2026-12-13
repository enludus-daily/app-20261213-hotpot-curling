import StoreKit
import SwiftUI

/// Pro（買い切り）。無料の最後の皿を終えた日・今夜の一皿で星 3 の日の直後と、鍵のかかった皿を開こうとしたときだけ出す
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .foregroundStyle(Theme.rice)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Theme.panelHigh))
                        }
                        .accessibilityLabel(Text("閉じる"))
                        .accessibilityIdentifier("paywall.close")
                    }
                    HStack(spacing: 6) {
                        ForEach(PotStyle.allCases, id: \.self) { PotIcon(style: $0, size: 70) }
                    }
                    Text("なべカーリング Pro")
                        .font(Theme.title(30))
                        .foregroundStyle(Theme.rice)
                    Text(app.isPro ? L("Pro を使っています。ありがとうございます") : L("冬じゅう遊べる。1 回の買い切りで、ずっと"))
                        .font(Theme.body)
                        .foregroundStyle(Theme.frost)
                        .multilineTextAlignment(.center)
                    VStack(spacing: 10) {
                        feature(icon: "square.grid.3x3.fill", title: "皿が 10 → 30", detail: "氷の柱・二本の柱・氷の門、小さく遠い鍋、もちの入る注文")
                        feature(icon: "arrow.uturn.backward", title: "1 皿に 1 回、1 投もどせる", detail: "ふちでこげた 1 投を取り消して、もう一度ねらえる")
                        feature(icon: "paintpalette.fill", title: "鍋が 1 → 4", detail: "銅の鍋・白い土鍋・鉄のすき焼き鍋")
                        feature(icon: "flame.fill", title: "今夜の一皿は、ずっと無料", detail: "毎日ちがう鍋と配り。Pro がなくても毎晩あそべる")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if let message {
                    Text(message).font(Theme.caption).foregroundStyle(Theme.rice)
                }
                buyButton
                Button {
                    Task {
                        busy = true
                        await app.store.restore()
                        busy = false
                        message = app.isPro ? L("購入を復元しました") : L("復元できる購入はありませんでした")
                    }
                } label: {
                    Text("購入を復元")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.frost)
                        .frame(minHeight: 36)
                }
                .disabled(busy)
                .accessibilityIdentifier("paywall.restore")
                Text("1 回の買い切り。広告なし。家族で共有できます。")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.frost)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 6)
            .background(Theme.night.opacity(0.94).ignoresSafeArea())
        }
    }

    @ViewBuilder
    private var buyButton: some View {
        if app.isPro {
            Button { dismiss() } label: { Text("Pro を使っています") }
                .buttonStyle(BrothButtonStyle(prominent: false))
                .accessibilityIdentifier("paywall.buy")
        } else if let product = app.store.products.first {
            Button {
                Task {
                    busy = true
                    let result = await app.store.purchase(product)
                    busy = false
                    switch result {
                    case .purchased:
                        message = L("ありがとうございます。30 の皿が開きました")
                        Feel.shared.notify(.success)
                    case .pending: message = L("承認を待っています")
                    case .failed: message = L("購入できませんでした。時間をおいて試してください")
                    case .cancelled: break
                    }
                }
            } label: {
                Text("Pro にする \(product.displayPrice)（買い切り）")
            }
            .buttonStyle(BrothButtonStyle())
            .disabled(busy)
            .accessibilityIdentifier("paywall.buy")
        } else {
            Button {
                Task { await app.store.load() }
            } label: {
                Text(app.store.loadState == .loading ? L("値段を読み込んでいます") : L("値段を読み込めませんでした。もう一度"))
            }
            .buttonStyle(BrothButtonStyle(prominent: false))
            .accessibilityIdentifier("paywall.buy")
        }
    }

    private func feature(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.broth)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Theme.night.opacity(0.6)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.label).foregroundStyle(Theme.rice)
                Text(detail).font(Theme.body).foregroundStyle(Theme.frost)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .icePlate(radius: Theme.radiusM)
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            Form {
                Section {
                    Toggle("音", isOn: $app.settings.sound)
                    Toggle("振動", isOn: $app.settings.haptics)
                }
                Section {
                    ForEach(PotStyle.allCases, id: \.self) { style in
                        Button {
                            if style.isPro && !app.isPro {
                                app.showSettings = false
                                app.showPaywall = true
                            } else {
                                app.progress.potStyle = style
                                app.save()
                            }
                        } label: {
                            HStack {
                                PotIcon(style: style, size: 36, steam: false)
                                Text(style.nameKey).foregroundStyle(Theme.rice)
                                Spacer()
                                if style.isPro && !app.isPro {
                                    Image(systemName: "lock.fill").foregroundStyle(Theme.frost)
                                } else if app.potStyle == style {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.broth)
                                }
                            }
                        }
                    }
                } header: {
                    Text("鍋")
                }
                Section {
                    Button("Pro について") {
                        app.showSettings = false
                        app.showPaywall = true
                    }
                    Button("はじめの案内をもう一度") {
                        app.showSettings = false
                        app.showOnboarding = true
                    }
                } footer: {
                    Text("記録はこの端末の中だけに残ります。集めたり送ったりしません。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.nightBackground().ignoresSafeArea())
            .navigationTitle(Text("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                        .accessibilityIdentifier("settings.close")
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(Theme.broth)
    }
}
