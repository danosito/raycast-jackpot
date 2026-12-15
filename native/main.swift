// SPDX-License-Identifier: GPL-2.0-only
import AppKit

private func fail(_ message: String) -> Never {
    fputs("777: \(message)\n", stderr)
    exit(1)
}

private func trace(_ message: String) {
    if ProcessInfo.processInfo.environment["SLOTS_TRACE"] != nil { print(message) }
}

// A second hotkey press forwards just one small message to the active player.
// A synchronous acknowledgement also covers simultaneous cold starts. There is
// no login item, permanent daemon, listening network socket or file queue.
private let name = "local.raycast-777.\(getuid()).v2" as CFString
private func forward(_ spin: Spin) -> Bool {
    guard let peer = CFMessagePortCreateRemote(nil, name),
          let data = try? JSONEncoder().encode(spin) else { return false }
    let status = CFMessagePortSendRequest(peer, 1, data as CFData, 1, 2, CFRunLoopMode.defaultMode.rawValue, nil)
    return status == kCFMessagePortSuccess || status == kCFMessagePortReceiveTimeout
}

private final class Player {
    let assets = Bundle.main.executableURL!.deletingLastPathComponent()
    let machine: Machine
    var sound: Sound?
    var active = 0

    init() throws { machine = try Machine(assets: assets) }

    func start(_ spin: Spin) {
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        if spin.volume > 0 && sound == nil {
            do { sound = try Sound(assets: assets) }
            catch { fputs("777: audio unavailable: \(error)\n", stderr) }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let panel = machine.show(spin, on: screen)
        CATransaction.commit()
        if spin.volume > 0 {
            do { try sound?.play(spin) }
            catch { fputs("777: playback failed: \(error)\n", stderr) }
        }
        active += 1
        trace("spin=\(spin.value) active=\(active) frame=\(panel.frame) audio=\(sound != nil)")

        if spin.jackpot {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(Spin.celebration) / Spin.fps) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = false
                NSWorkspace.shared.open(URL(string: "raycast://confetti")!, configuration: config) { app, error in
                    if let error { fputs("777: confetti: \(error)\n", stderr) }
                    trace("confetti=\(app?.localizedName ?? "unknown")")
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Spin.duration + 0.3) { [self] in
            panel.close()
            active -= 1
            if active == 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                    if active == 0 { NSApp.terminate(nil) }
                }
            }
        }
    }
}

let args = CommandLine.arguments
guard (3...5).contains(args.count), let size = Int(args[1]), let volume = Float(args[2]),
      let pack = SoundPack(rawValue: args.count == 5 ? args[4] : "gamblecore") else {
    fail("usage: slots SIZE VOLUME [1...64|random] [gamblecore|chaos|arcade|classic]")
}
let value = args.count < 4 || args[3] == "random" ? Int.random(in: 1...64) : (Int(args[3]) ?? 0)
let request = Spin(value: value, size: size, volume: volume, pack: pack)
guard request.valid else { fail("invalid size, volume or dice value") }
if forward(request) { exit(0) }

private var player: Player!
guard let port = CFMessagePortCreateLocal(nil, name, { _, _, data, _ in
    if let data, let spin = try? JSONDecoder().decode(Spin.self, from: data as Data), spin.valid {
        player.start(spin)
    }
    return nil
}, nil, nil) else {
    if forward(request) { exit(0) }
    fail("cannot contact the overlay player")
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
do { player = try Player() }
catch { fail("cannot load sprite sheets: \(error)") }
CFMessagePortSetDispatchQueue(port, .main)
DispatchQueue.main.async { player.start(request) }
app.run()
