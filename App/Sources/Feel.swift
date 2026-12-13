import AVFoundation
import UIKit

/// 手応えの音（その場で作る短い音。外の音源は使わない）と振動
@MainActor
final class Feel {
    static let shared = Feel()

    enum Sound: CaseIterable {
        /// 投げた：氷をすべり出す
        case whoosh
        /// みがく：ブラシのこすれ
        case brush
        /// 具どうしが当たる
        case clack
        /// 鍋に入った（だしにぽちゃん）
        case plop
        /// まんなか（煮えごろ）
        case simmer
        /// こげた：じゅっ
        case sizzle
        /// 卓から落ちた
        case drop
        /// 星
        case chime
    }

    var soundOn = true
    var hapticsOn = true
    /// 撮影・UI テストでは鳴らさない
    var allowed = true

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var started = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)

    private init() {}

    private func start() {
        guard !started, let format else { return }
        started = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<6 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        for s in Sound.allCases { buffers[s] = Self.make(s, format: format) }
        try? engine.start()
    }

    func play(_ sound: Sound, volume: Float = 1) {
        guard allowed, soundOn else { return }
        start()
        guard engine.isRunning, let buffer = buffers[sound], !players.isEmpty else { return }
        let p = players[next % players.count]
        next += 1
        p.volume = volume
        p.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !p.isPlaying { p.play() }
    }

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1) {
        guard allowed, hapticsOn else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: max(0.2, min(1, intensity)))
    }

    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard allowed, hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    func tick() {
        guard allowed, hapticsOn else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private static func make(_ s: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let length: Double = switch s {
        case .whoosh: 0.35
        case .brush: 0.09
        case .clack: 0.08
        case .plop: 0.22
        case .simmer: 0.5
        case .sizzle: 0.45
        case .drop: 0.3
        case .chime: 0.6
        }
        let frames = AVAudioFrameCount(rate * length)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var seed: UInt32 = 12_345
        func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24) * 2 - 1
        }
        var low: Float = 0
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let u = t / length
            var v: Float = 0
            switch s {
            case .whoosh:
                low += (noise() - low) * Float(0.05 + 0.25 * u)
                v = low * Float(sin(u * .pi)) * 0.9
            case .brush:
                v = noise() * Float(1 - u) * 0.35
            case .clack:
                v = Float(sin(2 * .pi * 1_350 * t) + 0.5 * sin(2 * .pi * 2_100 * t)) * Float(exp(-t * 60)) * 0.7 + noise() * Float(exp(-t * 120)) * 0.3
            case .plop:
                let f = 520 - 300 * u
                v = Float(sin(2 * .pi * f * t)) * Float(exp(-t * 14)) * 0.7
            case .simmer:
                let f = 660.0
                v = Float(sin(2 * .pi * f * t) * 0.5 + sin(2 * .pi * f * 1.5 * t) * 0.3) * Float(exp(-t * 6)) * 0.6
            case .sizzle:
                low += (noise() - low) * 0.6
                v = (noise() - low) * Float(exp(-t * 5)) * 0.4
            case .drop:
                let f = 300 - 200 * u
                v = Float(sin(2 * .pi * f * t)) * Float(1 - u) * 0.5
            case .chime:
                v = Float(sin(2 * .pi * 880 * t) * 0.5 + sin(2 * .pi * 1_320 * t) * 0.25 + sin(2 * .pi * 1_760 * t) * 0.12) * Float(exp(-t * 4)) * 0.6
            }
            data[i] = v
        }
        return buf
    }
}
