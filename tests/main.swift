import AppKit
import AVFoundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("assets")
let atlas = try JSONDecoder().decode(Atlas.self, from: Data(contentsOf: assets.appendingPathComponent("frames.json")))
let machine = try Machine(assets: assets)
precondition(atlas.sheets.map(\.name) == ["cabinet", "left", "middle", "right", "cover"])
for sheet in atlas.sheets {
    let png = NSBitmapImageRep(data: try Data(contentsOf: assets.appendingPathComponent(sheet.name + ".png")))!
    let bounds = CGRect(x: 0, y: 0, width: png.pixelsWide, height: png.pixelsHigh)
    for id in Set(sheet.clips.values.flatMap { $0 }) { precondition(bounds.contains(sheet.tile(id))) }
}
struct Reference: Decodable { let documents: [Int] }
let references = try JSONDecoder().decode([String: Reference].self,
    from: Data(contentsOf: root.appendingPathComponent("tests/results.json")))
var combinations = Set<[Int]>()
for value in 1...64 {
    let spin = Spin(value: value, size: 176, volume: 0)
    precondition(spin.valid && combinations.insert(spin.symbols).inserted)
    precondition(value == 1 + spin.symbols[0] + 4 * spin.symbols[1] + 16 * spin.symbols[2])
    precondition(spin.triple == (Set(spin.symbols).count == 1))
    precondition(spin.jackpot == (spin.symbols == [3, 3, 3]))
    precondition(spin.skin == .classic && spin.celebrationAction == (value == 64 ? .confetti : nil))
    var pink = spin
    pink.skin = .pink
    pink.jackpotAction = .research
    let forwarded = try JSONDecoder().decode(Spin.self, from: JSONEncoder().encode(pink))
    precondition(forwarded.skin == .pink && forwarded.celebrationAction == (value == 64 ? .research : nil))
    precondition(pink.timeline(atlas.sheets) == spin.timeline(atlas.sheets))
    let expected = references[String(value)]!.documents
    precondition([1] + spin.endings + [2] == expected)
    let tracks = spin.timeline(atlas.sheets)
    precondition(tracks.count == 5 && tracks.allSatisfy { $0.count == 200 })
    let light = atlas.sheets[0].clip(1)
    precondition(tracks[0][0...99].allSatisfy { $0 == light[0] })
    precondition((tracks[0][100] == light[1]) == spin.triple)
    precondition(tracks[0].last == light[0])
    for i in 0...2 {
        let reel = atlas.sheets[i + 1]
        let ending = expected[i + 1]
        precondition(Array(tracks[i + 1].prefix(20)) == reel.clip(8 + i * 6))
        precondition(Array(tracks[i + 1].suffix(180)) == reel.clip(ending))
        precondition((20...111).contains(spin.stops[i]))
    }
    let layers = machine.layers(for: spin, side: 176)
    precondition(layers.sublayers!.count == 5)
    for layer in layers.sublayers![1...] {
        let animation = layer.animation(forKey: "spin") as! CAKeyframeAnimation
        precondition(animation.values?.count == 200 && animation.duration == Spin.duration)
    }
}

// Snapshot the same CALayers as the live overlay, without capturing the desktop.
let size = atlas.size
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for (value, frame) in [(64, 10), (64, 53), (64, 125), (64, 199), (40, 199), (22, 185)] {
    let spin = Spin(value: value, size: size, volume: 0)
    context.clear(CGRect(x: 0, y: 0, width: size, height: size))
    machine.layers(for: spin, side: CGFloat(size), still: frame).render(in: context)
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    // A red pixel from the crossbar of each settled seven. This also catches
    // a flipped contentsRect: valid tile IDs alone do not ensure correct art.
    if frame == 199 {
        let red = [100, 200, 300].map { x in
            let pixel = bitmap.colorAt(x: x, y: 207)!.usingColorSpace(.deviceRGB)!
            return pixel.redComponent > 0.75 && pixel.greenComponent < 0.15 && pixel.blueComponent < 0.15
        }
        precondition(red == spin.symbols.map { $0 == 3 })
    }
    let png = bitmap.representation(using: .png, properties: [:])!
    try png.write(to: root.appendingPathComponent(".build/spin-\(value)-\(frame).png"))
    let pink = Spin(value: value, size: size, volume: 0, skin: .pink)
    let live = machine.layers(for: pink, side: CGFloat(size))
    precondition(live.sublayers!.count > 5 && live.sublayers![5].animation(forKey: "opacity") != nil)
    context.clear(CGRect(x: 0, y: 0, width: size, height: size))
    machine.layers(for: pink, side: CGFloat(size), still: frame).render(in: context)
    let colored = NSBitmapImageRep(cgImage: context.makeImage()!)
    let trim = colored.colorAt(x: 160, y: 395)!.usingColorSpace(.deviceRGB)!
    precondition(trim.redComponent > trim.greenComponent && trim.blueComponent > trim.greenComponent)
    let swatch = colored.representation(using: .png, properties: [:])!
    try swatch.write(to: root.appendingPathComponent(".build/pink-\(value)-\(frame).png"))
}
print("OK: 64 combinations, four triples, one jackpot, all animation tracks and atlas bounds")

// Exercise the distributed samples even on machines that have a local voice pack.
let bank = try Soundtrack(assets: assets, local: nil)
precondition(bank.overrides.isEmpty)
for pack in SoundPack.allCases {
    for value in 1...64 {
        var track = bank
        let spin = Spin(value: value, size: 176, volume: 0.45, pack: pack)
        let mix = track.render(spin, at: 0)
        precondition(!mix.pcm.isEmpty && mix.pcm.count <= Soundtrack.samplesPerFrame * 216)
        precondition(mix.pcm.allSatisfy { $0.isFinite && abs($0) <= 1 })
        let speaks = pack == .gamblecore || pack == .chaos
        precondition(mix.cues.contains(.go) == speaks)
        precondition(mix.cues.contains(.winning) == (speaks && spin.triple))
        precondition(mix.cues.contains(.dang) == (speaks && !spin.triple))
        precondition(mix.cues.contains(.buzzer) == (speaks && !spin.triple))
        precondition(mix.cues.contains(pack == .classic ? .jackpot : .arcadeJackpot) == spin.jackpot)
        let overlap = track.render(spin, at: 0.05)
        precondition(overlap.cues.contains(.go) == (pack == .chaos))
        if pack == .gamblecore { precondition(overlap.hasVoice == spin.jackpot) }
        if pack == .arcade && !spin.triple {
            precondition(mix.cues == [.roll, .ticks, .stop0, .stop1, .stop2])
            precondition(overlap.cues == mix.cues)
        }
    }
}
var quiet = bank
precondition(quiet.render(Spin(value: 64, size: 176, volume: 0), at: 0).pcm.isEmpty)
print("OK: four sound packs × 64 results, mute, overlapping presses, jackpot priority")

// Opt-in local previews for headphones, never included in the bundle.
if ProcessInfo.processInfo.environment["SLOTS_PREVIEW"] != nil {
    let local = try Soundtrack(assets: assets)
    print("Using local overrides:", local.overrides.map(\.rawValue).sorted())
    let format = AVAudioFormat(standardFormatWithSampleRate: Double(Soundtrack.rate), channels: 1)!
    for (name, source) in [("local", local), ("release", bank)] {
        for value in [40, 64] {
            var track = source
            let mix = track.render(Spin(value: value, size: 176, volume: 0.45), at: 0)
            let url = root.appendingPathComponent(".build/\(name)-\(value).wav")
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(mix.pcm.count))!
            buffer.frameLength = buffer.frameCapacity
            buffer.floatChannelData![0].update(from: mix.pcm, count: mix.pcm.count)
            try file.write(from: buffer)
        }
    }
}
