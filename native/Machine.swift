// SPDX-License-Identifier: GPL-2.0-only
import AppKit

// Independent Core Animation timelines share the same textures. Both skins
// use exactly the same reel images and tile coordinates.
final class Machine {
    private let atlas: Atlas
    private let images: [CGImage]
    private let pink: [CGImage]
    private let glint: CGImage

    init(assets: URL) throws {
        let data = try Data(contentsOf: assets.appendingPathComponent("frames.json"))
        atlas = try JSONDecoder().decode(Atlas.self, from: data)
        func load(_ name: String) throws -> CGImage {
            let file = assets.appendingPathComponent(name + ".png")
            // Decode on first use: a classic spin never uploads pink textures.
            let options = [kCGImageSourceShouldCache: true] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, options) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return image
        }
        let classic = try atlas.sheets.map { try load($0.name) }
        images = classic
        pink = try atlas.sheets.enumerated().map { index, sheet in
            if sheet.name == "cabinet" || sheet.name == "cover" { return try load("pink/" + sheet.name) }
            return classic[index]
        }
        glint = try load("pink/glint")
    }

    func layers(for spin: Spin, side: CGFloat, still: Int? = nil) -> CALayer {
        let root = CALayer()
        root.frame = CGRect(x: 0, y: 0, width: side, height: side)
        let scale = side / CGFloat(atlas.size)
        for (i, frames) in spin.timeline(atlas.sheets).enumerated() {
            let sheet = atlas.sheets[i]
            let image = spin.skin == .pink ? pink[i] : images[i]
            let layer = CALayer()
            // AppKit places layers from the bottom left, PNG tiles from the top left.
            let rect = CGRect(x: sheet.x, y: atlas.size - sheet.y - sheet.h, width: sheet.w, height: sheet.h)
            layer.frame = rect.applying(CGAffineTransform(scaleX: scale, y: scale))
            layer.contents = image
            let unit = CGAffineTransform(scaleX: 1 / CGFloat(image.width), y: 1 / CGFloat(image.height))
            func tile(_ index: Int) -> CGRect {
                var tile = sheet.tile(index)
                tile.origin.y = CGFloat(image.height) - tile.maxY
                return tile.applying(unit)
            }
            layer.contentsRect = tile(frames[still ?? frames.count - 1])
            if still == nil && frames.contains(where: { $0 != frames[0] }) {
                let motion = CAKeyframeAnimation(keyPath: "contentsRect")
                motion.calculationMode = .discrete
                motion.values = frames.map { NSValue(rect: tile($0)) }
                motion.duration = Spin.duration
                layer.add(motion, forKey: "spin")
            }
            root.addSublayer(layer)
        }
        if spin.skin == .pink { sparkle(root, scale: scale, still: still) }
        return root
    }

    private func sparkle(_ root: CALayer, scale: CGFloat, still: Int?) {
        // Fixed anchors keep the flashes off the moving symbols. Offset phases
        // so the glitter chases around the trim instead of blinking in unison.
        let anchors: [(CGFloat, CGFloat, CGFloat)] = [
            (70, 99, 46), (126, 85, 24), (188, 81, 31), (298, 92, 40), (349, 126, 29),
            (355, 269, 37), (329, 357, 44), (247, 383, 30), (116, 367, 24), (51, 383, 47), (51, 193, 26)
        ]
        for (i, (x, y, diameter)) in anchors.enumerated() {
            let star = CALayer()
            star.contents = glint
            star.position = CGPoint(x: x * scale, y: (CGFloat(atlas.size) - y) * scale)
            star.bounds.size = CGSize(width: diameter * scale, height: diameter * scale)
            let cycle = 1.08 + 0.13 * Double(i % 4)
            let phase = (Double(i) * 0.382).truncatingRemainder(dividingBy: 1)
            if let still {
                let t = (Double(still) / Spin.fps / cycle + phase).truncatingRemainder(dividingBy: 1)
                star.opacity = Float(max(0, 1 - abs(t - 0.25) * 4))
            } else {
                for key in ["opacity", "transform.scale"] {
                    let pulse = CAKeyframeAnimation(keyPath: key)
                    pulse.values = key == "opacity" ? [0, 1, 0, 0] : [0.2, 1.15, 0.3, 0.2]
                    pulse.keyTimes = [0, 0.25, 0.5, 1]
                    pulse.duration = cycle
                    pulse.timeOffset = phase * cycle
                    pulse.repeatCount = .infinity
                    star.add(pulse, forKey: key)
                }
            }
            root.addSublayer(star)
        }
    }

    func show(_ spin: Spin, on screen: NSScreen) -> NSPanel {
        let area = screen.visibleFrame
        let side = min(CGFloat(spin.size), area.width, area.height)
        let frame = CGRect(x: CGFloat.random(in: area.minX...(area.maxX - side)).rounded(),
                           y: CGFloat.random(in: area.minY...(area.maxY - side)).rounded(),
                           width: side, height: side)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.animationBehavior = .none
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        let root = layers(for: spin, side: side)
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, 0.02, 0.94, 1]
        fade.duration = Spin.duration + 0.28
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        root.add(fade, forKey: "fade")
        view.layer = root
        view.wantsLayer = true
        panel.contentView = view
        panel.orderFrontRegardless()
        return panel
    }
}
