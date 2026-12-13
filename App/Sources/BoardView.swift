import SwiftUI

/// 氷の卓（上から見た長い卓）。上になぞると強く、横になぞると向きが変わる。すべっている間に叩くとみがく
struct BoardView: View {
    @Environment(AppModel.self) private var app
    let model: PlayModel
    @State private var dragStart: (aim: Double, power: Double)?
    @State private var lastTick = 0

    var body: some View {
        // Canvas の描画の中で読むだけでは描き直されないので、ここで読んで変化を見張る
        let _ = (model.table, model.phase, model.aim, model.power, model.spin, model.selected, model.lastOutcome, model.isSweeping)
        GeometryReader { proxy in
            let scale = min(proxy.size.width / Table.width, proxy.size.height / Table.height)
            let size = CGSize(width: Table.width * scale, height: Table.height * scale)
            ZStack {
                Canvas(rendersAsynchronously: false) { ctx, _ in
                    draw(&ctx, scale: scale, size: size)
                }
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
                .gesture(drag(size: size))
                .simultaneousGesture(TapGesture().onEnded { model.sweep() })
                .accessibilityElement()
                .accessibilityLabel(Text("氷の卓"))
                .accessibilityHint(Text("上になぞると強く、横になぞると向きが変わる"))
                .accessibilityIdentifier("board")
                powerMeter
                    .frame(width: 14, height: size.height * 0.46)
                    .position(x: 16, y: size.height * 0.72)
                    .opacity(model.phase == .aiming ? 1 : 0.25)
                    .allowsHitTesting(false)
            }
            .frame(width: size.width, height: size.height)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    private func point(_ x: Double, _ y: Double, _ s: CGFloat) -> CGPoint {
        CGPoint(x: x * s, y: (Table.height - y) * s)
    }

    private func drag(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { v in
                guard model.phase == .aiming else { return }
                let start = dragStart ?? (model.aim, model.power)
                if dragStart == nil { dragStart = start }
                model.aim = max(-Table.aimRange, min(Table.aimRange, start.aim + Double(v.translation.width / size.width) * 0.6))
                model.power = max(0, min(1, start.power - Double(v.translation.height / (size.height * 0.75))))
                let tick = Int(model.power * 20)
                if tick != lastTick {
                    lastTick = tick
                    Feel.shared.tick()
                }
            }
            .onEnded { _ in dragStart = nil }
    }

    private var powerMeter: some View {
        ZStack(alignment: .bottom) {
            Capsule().fill(Theme.ink.opacity(0.55))
            GeometryReader { g in
                Capsule()
                    .fill(LinearGradient(colors: [Theme.iceLine, Theme.broth, Theme.danger], startPoint: .bottom, endPoint: .top))
                    .frame(height: max(6, g.size.height * model.power))
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .padding(2)
        }
    }

    // MARK: - 描く

    private func draw(_ ctx: inout GraphicsContext, scale s: CGFloat, size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        let ice = Path(roundedRect: rect, cornerRadius: 14 * s)
        ctx.fill(ice, with: .linearGradient(Gradient(colors: [Theme.iceDeep, Theme.ice, Theme.ice]),
                                            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        // 霜の粒
        var seed: UInt64 = 7
        for _ in 0..<70 {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let x = CGFloat(seed >> 40 & 0xFFFF) / 65_535 * size.width
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let y = CGFloat(seed >> 40 & 0xFFFF) / 65_535 * size.height
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.2, height: 2.2)), with: .color(.white.opacity(0.9)))
        }
        // 線：まんなか・投げる線・手前の輪
        ctx.stroke(Path { p in
            p.move(to: point(Table.width / 2, 0, s)); p.addLine(to: point(Table.width / 2, Table.height, s))
        }, with: .color(Theme.iceLine.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
        for y in [110.0, 300.0] {
            ctx.stroke(Path { p in
                p.move(to: point(0, y, s)); p.addLine(to: point(Table.width, y, s))
            }, with: .color(Theme.iceLine.opacity(y == 110 ? 0.7 : 0.35)), lineWidth: y == 110 ? 2 : 1)
        }
        let lp = point(Table.launchPoint.x, Table.launchPoint.y, s)
        ctx.stroke(Path(ellipseIn: CGRect(x: lp.x - 26 * s, y: lp.y - 26 * s, width: 52 * s, height: 52 * s)),
                   with: .color(Theme.iceLine.opacity(0.6)), lineWidth: 1.5)
        // 卓のふち
        ctx.stroke(ice, with: .color(Theme.iceLine), lineWidth: 2)

        // 鍋と湯気
        let pc = point(model.dish.pot.x, model.dish.pot.y, s)
        let pr = model.dish.pot.r * s
        Art.drawPot(in: &ctx, at: pc, r: pr, style: app.potStyle, glow: model.lastOutcome == .center ? 0.9 : 0)

        // ねらいの線
        if model.phase == .aiming, let kind = model.selectedKind {
            let v = Table.throwVelocity(aim: model.aim, power: model.power)
            let len = (60 + 230 * model.power) / (v.vx * v.vx + v.vy * v.vy).squareRoot()
            let end = point(Table.launchPoint.x + v.vx * len, Table.launchPoint.y + v.vy * len, s)
            ctx.stroke(Path { p in p.move(to: lp); p.addLine(to: end) },
                       with: .color(Theme.iceLine), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 7]))
            let ang = atan2(end.y - lp.y, end.x - lp.x)
            ctx.fill(Path { p in
                p.move(to: CGPoint(x: end.x + cos(ang) * 9, y: end.y + sin(ang) * 9))
                p.addLine(to: CGPoint(x: end.x + cos(ang + 2.4) * 8, y: end.y + sin(ang + 2.4) * 8))
                p.addLine(to: CGPoint(x: end.x + cos(ang - 2.4) * 8, y: end.y + sin(ang - 2.4) * 8))
                p.closeSubpath()
            }, with: .color(Theme.iceLine))
            // 回転の向き
            let sx = lp.x + CGFloat(model.spin) * 22 * s
            ctx.stroke(Path { p in
                p.addArc(center: lp, radius: 22 * s, startAngle: .degrees(model.spin > 0 ? -60 : 240),
                         endAngle: .degrees(model.spin > 0 ? 30 : 150), clockwise: model.spin < 0)
            }, with: .color(Theme.brothDeep), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            _ = sx
            Art.draw(kind, in: &ctx, at: lp, r: kind.radius * s)
        }

        // 具と氷
        for (i, b) in model.table.bodies.enumerated() where b.alive {
            let c = point(b.x, b.y, s)
            if let kind = b.kind {
                let turning = (i == model.table.thrown) ? b.spin * model.table.time * 2.4 : 0
                Art.draw(kind, in: &ctx, at: c, r: b.r * s, angle: turning)
                if let z = model.dish.pot.zone(x: b.x, y: b.y), model.phase != .sliding {
                    if z == .rim {
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - b.r * s - 2, y: c.y - b.r * s - 2, width: (b.r * s + 2) * 2, height: (b.r * s + 2) * 2)),
                                   with: .color(Theme.char), lineWidth: 2)
                    } else if model.dish.order[kind] == nil {
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - b.r * s - 2, y: c.y - b.r * s - 2, width: (b.r * s + 2) * 2, height: (b.r * s + 2) * 2)),
                                   with: .color(Theme.frost), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                    }
                }
            } else {
                Art.drawChunk(in: &ctx, at: c, r: b.r * s)
            }
        }

        // みがく（すべる具の前のブラシ）
        if model.isSweeping, let t = model.table.thrown, model.table.bodies.indices.contains(t) {
            let b = model.table.bodies[t]
            let sp = max(1, b.speed)
            let ahead = point(b.x + b.vx / sp * 26, b.y + b.vy / sp * 26, s)
            let wig = CGFloat(sin(model.table.time * 40)) * 6 * s
            for k in [-1.0, 1.0] {
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: ahead.x - 12 * s + wig * k, y: ahead.y))
                    p.addLine(to: CGPoint(x: ahead.x + 12 * s + wig * k, y: ahead.y))
                }, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }

        Art.drawSteam(in: &ctx, at: pc, r: pr, phase: model.table.time * 2)
    }
}
