// SPDX-License-Identifier: GPL-2.0-only
// SlotMachineAnimated timeline adapted from Telegram Android's SlotsDrawable.
import Foundation

enum SoundPack: String, Codable, CaseIterable {
    case gamblecore, chaos, arcade, classic
}

enum Skin: String, Codable, CaseIterable {
    case classic, pink
}

enum JackpotAction: String, Codable, CaseIterable {
    case confetti, research
}

struct Spin: Codable {
    static let fps = 60.0
    static let intro = 20
    static let frames = intro + 180
    static let duration = Double(frames) / fps
    static let celebration = frames - 100

    let value: Int
    let size: Int
    let volume: Float
    var pack: SoundPack = .gamblecore
    var skin: Skin = .classic
    var jackpotAction: JackpotAction = .confetti
    var celebrationAction: JackpotAction? { jackpot ? jackpotAction : nil }

    var valid: Bool { (1...64).contains(value) && (64...512).contains(size) && (0...1).contains(volume) }
    var jackpot: Bool { value == 64 }
    var triple: Bool { (value - 1).isMultiple(of: 21) }

    // Low to high pairs of bits: BAR, cherries, lemon, seven.
    var symbols: [Int] { (0..<3).map { ((value - 1) >> (2 * $0)) & 3 } }

    var endings: [Int] {
        symbols.enumerated().map { column, symbol in
            6 * column + (jackpot ? 3 : [5, 6, 7, 4][symbol])
        }
    }

    // Impact keys, before each reel's short settle/bounce. Different symbols
    // travel different distances, even on the same reel.
    var stops: [Int] {
        let impacts = [[9, 18, 36, 27], [38, 47, 28, 58], [91, 64, 82, 73]]
        return symbols.enumerated().map { Self.intro + impacts[$0.offset][$0.element] }
    }

    func timeline(_ sheets: [Sheet]) -> [[Int]] {
        let results = endings
        let lit = triple
        return sheets.enumerated().map { layer, sheet in
            switch layer {
            case 0:
                let light = sheet.clip(1)
                return (0..<Self.frames).map { frame in
                    let key = frame - Self.celebration + 1
                    return lit && light.indices.contains(key) ? light[key] : light[0]
                }
            case 1...3:
                return sheet.clip(8 + 6 * (layer - 1)) + sheet.clip(results[layer - 1])
            default:
                let handle = sheet.clip(2)
                return handle + Array(repeating: handle.last!, count: Self.frames - handle.count)
            }
        }
    }
}

struct Atlas: Decodable {
    let size: Int
    let sheets: [Sheet]
}

struct Sheet: Decodable {
    let name: String
    let x, y, w, h, columns: Int
    let clips: [String: [Int]]

    func clip(_ id: Int) -> [Int] { clips[String(id)]! }

    func tile(_ id: Int) -> CGRect {
        CGRect(x: (id % columns) * (w + 2) + 1, y: (id / columns) * (h + 2) + 1, width: w, height: h)
    }
}
