// SPDX-License-Identifier: GPL-2.0-only
import AVFoundation

// Mix a spin on the audio clock, not with separate main-thread timers. The
// mixer can also run offline so all 64 outcomes are testable without speakers.
struct Soundtrack {
    enum Cue: String, CaseIterable {
        case spin, stop0, stop1, stop2, win, jackpot
        case roll, ticks, buzzer, go, dang, winning, arcadeWin, arcadeJackpot

        var path: String {
            switch self {
            case .spin, .stop0, .stop1, .stop2, .win, .jackpot: return rawValue
            case .arcadeWin: return "arcade/win"
            case .arcadeJackpot: return "arcade/jackpot"
            default: return "arcade/" + rawValue
            }
        }
    }

    static let rate = 24_000
    static let samplesPerFrame = rate / Int(Spin.fps)
    static let localFolder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/raycast-jackpot/sounds")
    private var clips: [Cue: [Float]] = [:]
    private(set) var overrides: Set<Cue> = []
    private var lastPress = -Double.infinity
    private var speechUntil = -Double.infinity
    private var buzzUntil = -Double.infinity

    init(assets: URL, local: URL? = localFolder) throws {
        func load(_ file: URL) throws -> [Float] {
            let audio = try AVAudioFile(forReading: file)
            let format = audio.processingFormat
            guard format.sampleRate == Double(Self.rate), format.channelCount == 1,
                  (1...Int64(Self.rate * 2)).contains(audio.length),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.length))
            else { throw CocoaError(.fileReadCorruptFile) }
            try audio.read(into: buffer)
            guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            guard samples.allSatisfy(\.isFinite) else { throw CocoaError(.fileReadCorruptFile) }
            return samples
        }
        for cue in Cue.allCases {
            if let local, [.go, .dang, .winning, .ticks, .buzzer].contains(cue),
               let samples = try? load(local.appendingPathComponent(cue.rawValue + ".wav")) {
                clips[cue] = samples
                overrides.insert(cue)
            } else {
                clips[cue] = try load(assets.appendingPathComponent("sounds/\(cue.path).wav"))
            }
        }
    }

    struct Mix {
        var pcm: [Float] = []
        var cues: Set<Cue> = []
        var hasVoice: Bool { !cues.isDisjoint(with: [.go, .dang, .winning]) }
    }

    mutating func render(_ spin: Spin, at now: Double) -> Mix {
        var mix = Mix()
        guard spin.volume > 0 else { return mix }
        let step = Self.samplesPerFrame
        let limit = 216 * step
        mix.pcm.reserveCapacity(limit)
        func add(_ cue: Cue, _ frame: Int, _ gain: Float = 1, fadeAt: Int? = nil) {
            let sound = clips[cue]!
            let start = frame * step
            let count = min(sound.count, (fadeAt.map { $0 * step } ?? limit) - start)
            guard count > 0 else { return }
            if mix.pcm.count < start + count {
                mix.pcm.append(contentsOf: repeatElement(0, count: start + count - mix.pcm.count))
            }
            mix.cues.insert(cue)
            for k in 0..<count {
                let fade = fadeAt == nil && count == sound.count ? 1 : min(1, Float(count-k) / 800)
                mix.pcm[start+k] += sound[k] * gain * fade
            }
        }

        let stops = spin.stops
        let result = stops[2]
        let payout = max(result, Spin.celebration)
        let classic = spin.pack == .classic
        let chaos = spin.pack == .chaos
        let voice = chaos || spin.pack == .gamblecore
        let intro = voice && (chaos || (now - lastPress > 2.8 && now >= speechUntil))
        lastPress = now
        add(classic ? .spin : .roll, 0, intro ? 0.48 : 1, fadeAt: result)
        for (i, stop) in [Cue.stop0, .stop1, .stop2].enumerated() {
            add(stop, stops[i], classic ? 1 : 0.63)
        }
        if classic {
            if spin.triple { add(spin.jackpot ? .jackpot : .win, payout) }
            return mix
        }
        if intro { add(.go, 0, 1, fadeAt: result - 2) }
        add(.ticks, result - 18, intro ? 0.48 : 0.68, fadeAt: result)
        let line = spin.triple ? payout + 10 : result + 28
        let lineTime = now + Double(line) / Spin.fps
        let speak = voice && (chaos || spin.jackpot || lineTime >= speechUntil)
        if spin.triple {
            add(spin.jackpot ? .arcadeJackpot : .arcadeWin, payout, speak ? 0.51 : 1)
        } else if voice {
            let buzzTime = now + Double(result) / Spin.fps
            let distinct = buzzTime >= buzzUntil
            add(.buzzer, result + 1, chaos || distinct ? 0.74 : 0.19, fadeAt: line - 1)
            if distinct { buzzUntil = buzzTime + 0.4 }
        }
        if speak {
            let cue: Cue = spin.triple ? .winning : .dang
            add(cue, line)
            speechUntil = lineTime + Double(clips[cue]!.count) / Double(Self.rate) + 0.09
        }
        // Soft knee only on peaks. The clean part of the speech stays intact.
        for i in mix.pcm.indices where abs(mix.pcm[i]) > 0.72 {
            let x = mix.pcm[i]
            mix.pcm[i] = copysign(0.72 + 0.24 * tanh((abs(x) - 0.72) / 0.24), x)
        }
        return mix
    }
}
