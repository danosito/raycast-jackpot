// SPDX-License-Identifier: GPL-2.0-only
import AppKit

// Core Animation only moves UV rectangles. Every overlay reuses the same five
// textures and can run on its own timeline without a 60 Hz timer in Swift.
final class Machine {
    private let atlas: Atlas
    private let images: [CGImage]

    init(assets: URL) throws {
        let data = try Data(contentsOf: assets.appendingPathComponent("frames.json"))
        atlas = try JSONDecoder().decode(Atlas.self, from: data)
        images = try atlas.sheets.map { sheet in
            let file = assets.appendingPathComponent(sheet.name + ".png")
            let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, options) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return image
        }
    }

    func layers(for spin: Spin, side: CGFloat, still: Int? = nil) -> CALayer {
        let root = CALayer()
        root.frame = CGRect(x: 0, y: 0, width: side, height: side)
        let scale = side / CGFloat(atlas.size)
        for (i, frames) in spin.timeline(atlas.sheets).enumerated() {
            let sheet = atlas.sheets[i]
            let image = images[i]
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
        return root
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
