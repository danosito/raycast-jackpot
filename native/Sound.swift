// SPDX-License-Identifier: GPL-2.0-only
import AVFoundation
import QuartzCore

final class Sound {
    private struct Voice {
        let node = AVAudioPlayerNode()
        var until: Double = 0
        var jackpot = false
        var speaking = false
    }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: Double(Soundtrack.rate), channels: 1)!
    private var soundtrack: Soundtrack
    private var voices = (0..<12).map { _ in Voice() }

    init(assets: URL) throws {
        soundtrack = try Soundtrack(assets: assets)
        if ProcessInfo.processInfo.environment["SLOTS_TRACE"] != nil {
            print("Local cues:", soundtrack.overrides.map(\.rawValue).sorted())
        }
        for voice in voices {
            engine.attach(voice.node)
            #if compiler(>=6.4)
            if #available(macOS 27, *) {
                try engine.connectNode(voice.node, to: engine.mainMixerNode, format: format)
                continue
            }
            #endif
            engine.connect(voice.node, to: engine.mainMixerNode, format: format)
        }
        try engine.start()
    }

    func play(_ spin: Spin) throws {
        let now = CACurrentMediaTime()
        // Recycle finished sounds first, then effects, then dialogue. Keep
        // jackpots audible even during a flood of subsequent spins.
        func priority(_ v: Voice) -> Int {
            if v.until <= now { return 0 }
            return v.jackpot ? 3 : (v.speaking ? 2 : 1)
        }
        guard let i = voices.indices.min(by: {
            (priority(voices[$0]), voices[$0].until) < (priority(voices[$1]), voices[$1].until)
        }), priority(voices[i]) < 3 else { return }
        let mix = soundtrack.render(spin, at: now)
        guard !mix.pcm.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(mix.pcm.count))
        else { return }
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData![0].update(from: mix.pcm, count: mix.pcm.count)
        let node = voices[i].node
        node.stop()
        voices[i].until = now + Double(mix.pcm.count) / format.sampleRate
        voices[i].jackpot = spin.jackpot
        voices[i].speaking = mix.hasVoice
        let active = voices.filter { $0.until > now }.count
        engine.mainMixerNode.outputVolume = pow(Float(active), spin.pack == .chaos ? -0.8 : -0.6)
        node.volume = spin.volume
        node.scheduleBuffer(buffer)
        if !engine.isRunning { try engine.start() }
        #if compiler(>=6.4)
        if #available(macOS 27, *) {
            try node.playAudio()
            return
        }
        #endif
        node.play()
    }
}
