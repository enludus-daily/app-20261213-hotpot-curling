import SwiftUI

/// 冬の夜の鍋の卓。紺の夜・白く光る氷・黒い土鍋・だしの黄金・ふちのこげの赤。見出しは細長い太字（競技の電光板）
enum Theme {
    // 夜
    static let night = Color(hex: 0x0A111D)
    static let nightHigh = Color(hex: 0x132036)
    static let panel = Color(hex: 0x17253B)
    static let panelHigh = Color(hex: 0x213452)
    // 氷
    static let ice = Color(hex: 0xE8F4FB)
    static let iceDeep = Color(hex: 0xC4E0EF)
    static let iceLine = Color(hex: 0x5C9DC7)
    static let iceShadow = Color(hex: 0x8FB9D3)
    // 土鍋とだし
    static let donabe = Color(hex: 0x1D1B20)
    static let donabeHigh = Color(hex: 0x3A3540)
    static let broth = Color(hex: 0xE9B949)
    static let brothDeep = Color(hex: 0xC48A2A)
    static let brothLight = Color(hex: 0xF8DE95)
    static let char = Color(hex: 0xB4442E)
    // 文字
    static let rice = Color(hex: 0xF5F1E8)
    static let frost = Color(hex: 0xB3C6DA)
    static let ink = Color(hex: 0x14202F)
    static let danger = Color(hex: 0xF0714A)
    static let good = Color(hex: 0x8FD6A0)

    // 書体：見出しは細長い太字、数字は等幅
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.condensed) }
    static func heading(_ size: CGFloat = 20) -> Font { .system(size: size, weight: .bold).width(.condensed) }
    static let body = Font.system(size: 16, weight: .medium)
    static let label = Font.system(size: 17, weight: .bold).width(.condensed)
    static let caption = Font.system(size: 13, weight: .semibold)
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.condensed).monospacedDigit() }

    // 角丸の段階
    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 22

    /// 夜の地：上は紺、下は鍋の湯気のあたたかさ
    static func nightBackground() -> some View {
        ZStack {
            LinearGradient(colors: [night, nightHigh], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [broth.opacity(0.16), .clear], center: UnitPoint(x: 0.5, y: 0.0), startRadius: 10, endRadius: 420)
        }
        .allowsHitTesting(false)
    }
}

/// 氷の板：白く光る縁と、細い青の線
struct IcePlate: ViewModifier {
    var radius: CGFloat = Theme.radiusM
    var fill: Color = Theme.panel

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [Theme.ice.opacity(0.55), Theme.iceLine.opacity(0.25)],
                                                         startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 6)
                    .allowsHitTesting(false)
            )
    }
}

extension View {
    func icePlate(radius: CGFloat = Theme.radiusM, fill: Color = Theme.panel) -> some View {
        modifier(IcePlate(radius: radius, fill: fill))
    }
}

/// 主なボタン：だしの黄金の札。押すと沈む
struct BrothButtonStyle: ButtonStyle {
    var prominent = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label)
            .foregroundStyle(prominent ? Theme.ink : Theme.rice)
            .padding(.horizontal, 18)
            .frame(minHeight: 54)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                    .fill(prominent ? AnyShapeStyle(LinearGradient(colors: [Theme.brothLight, Theme.broth], startPoint: .top, endPoint: .bottom))
                                    : AnyShapeStyle(Theme.panelHigh))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                            .strokeBorder(prominent ? Theme.brothDeep : Theme.iceLine.opacity(0.6), lineWidth: 1.5)
                    )
                    .shadow(color: .black.opacity(configuration.isPressed ? 0.1 : 0.35), radius: configuration.isPressed ? 2 : 8,
                            y: configuration.isPressed ? 1 : 5)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// 画面の言葉を String Catalog に入れるための目印
func L(_ key: LocalizedStringKey) -> LocalizedStringKey { key }

extension Locale {
    var isJapanese: Bool { language.languageCode?.identifier == "ja" }
}
