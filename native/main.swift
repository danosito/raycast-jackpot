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
private let name = "local.raycast-777.\(getuid()).v3" as CFString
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
    private var launching = 0

    init() throws { machine = try Machine(assets: assets) }

    private func retireIfIdle() {
        guard active == 0 && launching == 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            if active == 0 && launching == 0 { NSApp.terminate(nil) }
        }
    }

    private func celebrate(_ action: JackpotAction) {
        switch action {
        case .confetti:
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            NSWorkspace.shared.open(URL(string: "raycast://confetti")!, configuration: config) { app, error in
                if let error { fputs("777: confetti: \(error)\n", stderr) }
                trace("confetti=\(app?.localizedName ?? "unknown")")
            }
        case .research:
            guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.googlecode.iterm2") != nil else {
                researchFailed("Install iTerm2 or choose Confetti in the 777 preferences.")
                return
            }
            // Launch off the animation thread. Keep the helper alive through the
            // macOS Automation prompt, not for the lifetime of the Pi sessions.
            let script = assets.appendingPathComponent("research.sh")
            launching += 1
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/bash")
                process.arguments = [script.path, "--launch"]
                let errors = Pipe()
                process.standardError = errors
                process.standardOutput = FileHandle.nullDevice
                let failure: String?
                do {
                    try process.run()
                    let detail = errors.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    failure = process.terminationStatus == 0 ? nil : String(decoding: detail.suffix(600), as: UTF8.self)
                } catch { failure = error.localizedDescription }
                DispatchQueue.main.async { [self] in
                    launching -= 1
                    if let failure { researchFailed(failure) }
                    retireIfIdle()
                }
            }
        }
    }

    private func researchFailed(_ detail: String) {
        let alert = NSAlert()
        alert.messageText = "777: Research could not start"
        alert.informativeText = detail.isEmpty ? "Check iTerm2, Pi and the claude-bridge provider." : detail
        alert.runModal()
    }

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

        if let action = spin.celebrationAction {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(Spin.celebration) / Spin.fps) { [self] in
                celebrate(action)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Spin.duration + 0.3) { [self] in
            panel.close()
            active -= 1
            retireIfIdle()
        }
    }
}

let args = CommandLine.arguments
guard (3...7).contains(args.count), let size = Int(args[1]), let volume = Float(args[2]),
      let pack = SoundPack(rawValue: args.count > 4 ? args[4] : "gamblecore"),
      let skin = Skin(rawValue: args.count > 5 ? args[5] : "classic"),
      let action = JackpotAction(rawValue: args.count > 6 ? args[6] : "confetti") else {
    fail("usage: slots SIZE VOLUME [1...64|random] [gamblecore|chaos|arcade|classic] [classic|pink] [confetti|research]")
}
let value = args.count < 4 || args[3] == "random" ? Int.random(in: 1...64) : (Int(args[3]) ?? 0)
let request = Spin(value: value, size: size, volume: volume, pack: pack, skin: skin, jackpotAction: action)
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
