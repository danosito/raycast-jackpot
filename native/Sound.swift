// SPDX-License-Identifier: GPL-2.0-only
import AVFoundation
import QuartzCore

// One shared mixer. Compose all cues against the audio clock so even a busy
// main thread can't put a stop or a chime on the wrong reel.
final class Sound {
    private struct Voice {
        let node = AVAudioPlayerNode()
        var until: Double = 0
        var jackpot = false
    }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 24_000, channels: 1)!
    private let roll, win, jackpot: [Float]
    private let clicks: [[Float]]
    private var voices = (0..<12).map { _ in Voice() }

    init(assets: URL) throws {
        func read(_ name: String) throws -> [Float] {
            let url = assets.appendingPathComponent("sounds/\(name).wav")
            let file = try AVAudioFile(forReading: url)
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
            try file.read(into: buffer)
            return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
        }
        roll = try read("spin")
        clicks = try (0...2).map { try read("stop\($0)") }
        win = try read("win")
        jackpot = try read("jackpot")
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
        // If saturated, recycle the oldest regular sound, never the animation.
        guard let i = voices.indices.filter({ voices[$0].until <= now || !voices[$0].jackpot })
            .min(by: { voices[$0].until < voices[$1].until }) else { return }
        let samples = Int(format.sampleRate / Spin.fps)
        let capacity = AVAudioFrameCount(samples * (Spin.frames + 20))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
        buffer.frameLength = capacity
        let output = UnsafeMutableBufferPointer(start: buffer.floatChannelData![0], count: Int(capacity))
        output.initialize(repeating: 0)
        var length = 0
        let stops = spin.stops
        let end = min(stops[2] * samples, roll.count)
        for k in 0..<end {
            output[k] = roll[k] * min(1, Float(end - k) / 800)
        }
        func add(_ sound: [Float], at frame: Int) {
            let start = frame * samples
            let count = min(sound.count, output.count - start)
            for k in 0..<count { output[start + k] += sound[k] }
            length = max(length, start + count)
        }
        for column in 0...2 { add(clicks[column], at: stops[column]) }
        if spin.triple {
            add(spin.jackpot ? jackpot : win, at: max(stops[2], Spin.celebration))
        }

        buffer.frameLength = AVAudioFrameCount(length)
        let node = voices[i].node
        node.stop()
        voices[i].until = now + Double(buffer.frameLength) / format.sampleRate
        voices[i].jackpot = spin.jackpot
        let active = voices.filter { $0.until > now }.count
        engine.mainMixerNode.outputVolume = 1 / sqrt(Float(active))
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
