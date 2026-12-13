import SwiftUI

/// 鍋の色（Pro で 3 つ増える）
enum PotStyle: String, Codable, CaseIterable, Sendable {
    case donabe, copper, white, iron

    var isPro: Bool { self != .donabe }
    var body: Color {
        switch self {
        case .donabe: Theme.donabe
        case .copper: Color(hex: 0x8A4A2A)
        case .white: Color(hex: 0xE9E2D6)
        case .iron: Color(hex: 0x2B3036)
        }
    }
    var high: Color {
        switch self {
        case .donabe: Theme.donabeHigh
        case .copper: Color(hex: 0xD08A55)
        case .white: Color(hex: 0xFFFFFF)
        case .iron: Color(hex: 0x56606B)
        }
    }
    var broth: Color {
        switch self {
        case .donabe: Theme.broth
        case .copper: Color(hex: 0xE58F4A)
        case .white: Color(hex: 0xF1E3C2)
        case .iron: Color(hex: 0xA6492F)
        }
    }
    var nameKey: LocalizedStringKey {
        switch self {
        case .donabe: "黒い土鍋"
        case .copper: "銅の鍋"
        case .white: "白い土鍋"
        case .iron: "鉄のすき焼き鍋"
        }
    }
}

/// 具と鍋を Canvas に描く（四角いマスや記号にしない）
enum Art {
    /// 具を 1 つ描く。c は中心、r は半径（画面の点）
    static func draw(_ kind: Kind, in ctx: inout GraphicsContext, at c: CGPoint, r: CGFloat, angle: Double = 0) {
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: .radians(angle))
        // 影
        g.fill(Path(ellipseIn: CGRect(x: -r * 0.95, y: -r * 0.7, width: r * 1.9, height: r * 1.9)), with: .color(.black.opacity(0.18)))
        switch kind {
        case .cabbage:
            let leaf = Path { p in
                let n = 9
                for i in 0...n {
                    let a = Double(i) / Double(n) * 2 * .pi
                    let rr = r * (i % 2 == 0 ? 1.0 : 0.9)
                    let pt = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
            }
            g.fill(leaf, with: .color(Color(hex: 0xF3F5DC)))
            // 外の葉の緑
            g.stroke(Path { p in p.addArc(center: .zero, radius: r * 0.82, startAngle: .degrees(-200), endAngle: .degrees(20), clockwise: false) },
                     with: .color(Color(hex: 0x7DB451)), style: StrokeStyle(lineWidth: r * 0.34, lineCap: .round))
            // 白い芯と葉脈
            g.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: r * 0.75)); p.addLine(to: CGPoint(x: 0, y: -r * 0.5))
                p.move(to: CGPoint(x: 0, y: r * 0.1)); p.addLine(to: CGPoint(x: -r * 0.5, y: -r * 0.35))
                p.move(to: CGPoint(x: 0, y: r * 0.1)); p.addLine(to: CGPoint(x: r * 0.5, y: -r * 0.35))
                p.move(to: CGPoint(x: 0, y: r * 0.45)); p.addLine(to: CGPoint(x: -r * 0.55, y: r * 0.1))
                p.move(to: CGPoint(x: 0, y: r * 0.45)); p.addLine(to: CGPoint(x: r * 0.55, y: r * 0.1))
            }, with: .color(Color(hex: 0xD9E3B0)), style: StrokeStyle(lineWidth: max(1, r * 0.12), lineCap: .round))
        case .tofu:
            let rect = CGRect(x: -r * 0.82, y: -r * 0.82, width: r * 1.64, height: r * 1.64)
            g.fill(Path(roundedRect: rect, cornerRadius: r * 0.22), with: .color(Color(hex: 0xFCFAF2)))
            g.stroke(Path(roundedRect: rect, cornerRadius: r * 0.22), with: .color(Color(hex: 0xD8D2BF)), lineWidth: max(1, r * 0.1))
            g.fill(Path(roundedRect: CGRect(x: -r * 0.6, y: -r * 0.62, width: r * 0.7, height: r * 0.22), cornerRadius: r * 0.1),
                   with: .color(.white))
        case .meatball:
            g.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
                   with: .radialGradient(Gradient(colors: [Color(hex: 0xA86A43), Color(hex: 0x6B3A20)]), center: CGPoint(x: -r * 0.3, y: -r * 0.3),
                                         startRadius: 0, endRadius: r * 1.3))
            for (dx, dy) in [(0.3, 0.2), (-0.35, 0.35), (0.1, -0.45), (0.5, -0.2), (-0.1, 0.55)] {
                g.fill(Path(ellipseIn: CGRect(x: r * dx - r * 0.1, y: r * dy - r * 0.1, width: r * 0.2, height: r * 0.2)),
                       with: .color(Color(hex: 0x4E2915)))
            }
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.55, y: -r * 0.6, width: r * 0.42, height: r * 0.3)), with: .color(.white.opacity(0.35)))
        case .shrimp:
            let body = Path { p in p.addArc(center: CGPoint(x: r * 0.15, y: 0), radius: r * 0.62, startAngle: .degrees(150), endAngle: .degrees(420), clockwise: false) }
            g.stroke(body, with: .color(Color(hex: 0xE8573A)), style: StrokeStyle(lineWidth: r * 0.62, lineCap: .round))
            g.stroke(body, with: .color(Color(hex: 0xF79A72)), style: StrokeStyle(lineWidth: r * 0.62, lineCap: .round, dash: [r * 0.08, r * 0.32]))
            // しっぽ
            let tail = Path { p in
                let base = CGPoint(x: r * 0.15 + cos(150 * .pi / 180) * r * 0.62, y: sin(150 * .pi / 180) * r * 0.62)
                p.move(to: base)
                p.addLine(to: CGPoint(x: base.x - r * 0.55, y: base.y - r * 0.05))
                p.addLine(to: CGPoint(x: base.x - r * 0.2, y: base.y + r * 0.45))
                p.closeSubpath()
            }
            g.fill(tail, with: .color(Color(hex: 0xC93A24)))
        case .shiitake:
            g.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
                   with: .radialGradient(Gradient(colors: [Color(hex: 0x9A6238), Color(hex: 0x5C3419)]), center: .zero, startRadius: 0, endRadius: r))
            // 飾り切りの星
            let star = Path { p in
                for k in 0..<3 {
                    let a = Double(k) * .pi / 3
                    p.move(to: CGPoint(x: cos(a) * r * 0.55, y: sin(a) * r * 0.55))
                    p.addLine(to: CGPoint(x: -cos(a) * r * 0.55, y: -sin(a) * r * 0.55))
                }
            }
            g.stroke(star, with: .color(Color(hex: 0xF4E6CC)), style: StrokeStyle(lineWidth: max(1.2, r * 0.16), lineCap: .round))
        case .leek:
            let rings: [(CGFloat, UInt32)] = [(1.0, 0xF6F8EC), (0.72, 0xDDEBC0), (0.46, 0xF6F8EC), (0.22, 0xB9D98B)]
            for (k, col) in rings {
                g.fill(Path(ellipseIn: CGRect(x: -r * k, y: -r * k, width: r * 2 * k, height: r * 2 * k)), with: .color(Color(hex: col)))
            }
            g.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0x9CC26B)), lineWidth: max(1, r * 0.1))
        case .mochi:
            let rect = CGRect(x: -r * 0.9, y: -r * 0.78, width: r * 1.8, height: r * 1.56)
            g.fill(Path(roundedRect: rect, cornerRadius: r * 0.55), with: .color(Color(hex: 0xFBF6EA)))
            for (dx, dy, s) in [(0.25, -0.2, 0.36), (-0.35, 0.25, 0.28), (0.4, 0.35, 0.2)] {
                g.fill(Path(ellipseIn: CGRect(x: r * dx - r * s / 2, y: r * dy - r * s / 2, width: r * s, height: r * s * 0.8)),
                       with: .color(Color(hex: 0xE2B867).opacity(0.85)))
            }
            g.stroke(Path(roundedRect: rect, cornerRadius: r * 0.55), with: .color(Color(hex: 0xDCCFB4)), lineWidth: max(1, r * 0.08))
        }
    }

    /// 動かない氷のかたまり
    static func drawChunk(in ctx: inout GraphicsContext, at c: CGPoint, r: CGFloat) {
        let poly = Path { p in
            let n = 7
            for i in 0..<n {
                let a = Double(i) / Double(n) * 2 * .pi + 0.3
                let rr = r * (i % 3 == 0 ? 1.04 : 0.93)
                let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.6, width: r * 2, height: r * 2)), with: .color(Theme.iceShadow.opacity(0.5)))
        ctx.fill(poly, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFFFFF), Color(hex: 0xA9D5EE)]),
                                             startPoint: CGPoint(x: c.x - r, y: c.y - r), endPoint: CGPoint(x: c.x + r, y: c.y + r)))
        ctx.stroke(poly, with: .color(Theme.iceLine.opacity(0.8)), lineWidth: 1.2)
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: c.x - r * 0.4, y: c.y - r * 0.2)); p.addLine(to: CGPoint(x: c.x + r * 0.1, y: c.y + r * 0.35))
        }, with: .color(.white), lineWidth: 1.5)
    }

    /// 鍋（上から見た土鍋）。center は中心、r はだしの半径
    static func drawPot(in ctx: inout GraphicsContext, at c: CGPoint, r: CGFloat, style: PotStyle, glow: Double = 0) {
        let outer = r * 1.16
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - outer - 3, y: c.y - outer + 4, width: (outer + 3) * 2, height: (outer + 3) * 2)),
                 with: .color(.black.opacity(0.28)))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - outer, y: c.y - outer, width: outer * 2, height: outer * 2)),
                 with: .radialGradient(Gradient(colors: [style.high, style.body]), center: CGPoint(x: c.x - outer * 0.4, y: c.y - outer * 0.5),
                                       startRadius: 0, endRadius: outer * 1.6))
        // 取っ手
        for side in [-1.0, 1.0] {
            let hx: CGFloat = side < 0 ? c.x - outer - 10 : c.x + outer - 2
            let h = CGRect(x: hx, y: c.y - 7, width: 12, height: 14)
            ctx.fill(Path(roundedRect: h, cornerRadius: 5), with: .color(style.body))
            ctx.stroke(Path(roundedRect: h, cornerRadius: 5), with: .color(style.high.opacity(0.7)), lineWidth: 1)
        }
        // だし
        let broth = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: broth),
                 with: .radialGradient(Gradient(colors: [Theme.brothLight, style.broth, Theme.brothDeep]), center: c, startRadius: 0, endRadius: r))
        // ふちのこげの帯
        let rim = Path { p in
            p.addEllipse(in: broth)
            let inner = r * Pot.middleZone
            p.addEllipse(in: CGRect(x: c.x - inner, y: c.y - inner, width: inner * 2, height: inner * 2))
        }
        ctx.fill(rim, with: .color(Theme.char.opacity(0.55)), style: FillStyle(eoFill: true))
        for k in 0..<18 {
            let a = Double(k) / 18 * 2 * .pi
            let rr = r * 0.9
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + cos(a) * rr - 1.5, y: c.y + sin(a) * rr - 1.5, width: 3, height: 3)),
                     with: .color(Color(hex: 0x5A1D10).opacity(0.6)))
        }
        // まんなか（煮えごろ）の輪
        let cz = r * Pot.centerZone
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - cz, y: c.y - cz, width: cz * 2, height: cz * 2)),
                   with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 4]))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)), with: .color(.white.opacity(0.8)))
        if glow > 0 {
            ctx.stroke(Path(ellipseIn: broth.insetBy(dx: -4, dy: -4)), with: .color(Theme.brothLight.opacity(glow)), lineWidth: 5)
        }
    }

    /// 湯気（数本の線）。phase で少しゆれる
    static func drawSteam(in ctx: inout GraphicsContext, at c: CGPoint, r: CGFloat, phase: Double) {
        for k in 0..<3 {
            let x0 = c.x + CGFloat(k - 1) * r * 0.45
            let path = Path { p in
                p.move(to: CGPoint(x: x0, y: c.y - r * 0.2))
                for s in 1...8 {
                    let t = Double(s) / 8
                    let x = x0 + CGFloat(sin(t * 5 + phase + Double(k) * 1.7)) * r * 0.12
                    p.addLine(to: CGPoint(x: x, y: c.y - r * 0.2 - CGFloat(t) * r * 1.15))
                }
            }
            ctx.stroke(path, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}

/// 具 1 つの小さな絵（札・注文・図鑑）
struct KindIcon: View {
    let kind: Kind
    var size: CGFloat = 28

    var body: some View {
        Canvas { ctx, s in
            Art.draw(kind, in: &ctx, at: CGPoint(x: s.width / 2, y: s.height / 2), r: min(s.width, s.height) * 0.4)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 小さな鍋の絵（ホームの皿の一覧）
struct PotIcon: View {
    var style: PotStyle = .donabe
    var size: CGFloat = 44
    var steam = true

    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height * 0.56)
            Art.drawPot(in: &ctx, at: c, r: s.width * 0.34, style: style)
            if steam { Art.drawSteam(in: &ctx, at: c, r: s.width * 0.34, phase: 0.6) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
