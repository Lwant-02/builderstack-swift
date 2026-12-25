// What the package reads (PBI-011): Resources/icons.json, written by `pnpm bs swift` from core's native
// description of each free icon (core/src/native.ts). Nothing here decides how an icon looks, moves or sounds: the
// numbers are core's, the same ones the web plays.

import Foundation

/// The whole file: the keyframes every track has, the styles, their effects, Bubbly's squish and every free icon.
struct IconSet: Decodable {
    let frames: Int
    let looks: [String: Look]
    let effects: Effects
    let squish: Track
    let icons: [IconData]
}

/// How a style paints a drawing: its line width, what it does to each kind of part, and its effect, if it has one.
struct Look: Decodable {
    let sw: Double
    let parts: [String: PartPaint]
    let effect: String?
}

/// How a style paints one kind of part. A colour is "fg" (the icon colour), "cut" (cut out of what's under it), "none"
/// or a #hex; a dash is in shares of the part's length.
struct PartPaint: Decodable {
    let fill: String?
    let stroke: String?
    let fo: Double?
    let so: Double?
    let sw: Double?
    let dash: [Double]?
    let glass: Bool?
}

/// Glass's, Bubbly's and Sticker's effects, in grid units (core's NATIVE_EFFECTS).
struct Effects: Decodable {
    struct Glass: Decodable {
        struct Gradient: Decodable {
            let from: [Double]
            let to: [Double]
            let alphaFrom: Double
            let alphaTo: Double
        }
        let gradient: Gradient
        let erode: Double
        let blur: Double
        let dx: Double
        let dy: Double
        let opacity: Double
    }
    struct Bubbly: Decodable {
        struct Gloss: Decodable { let dx: Double; let dy: Double; let blur: Double; let opacity: Double }
        struct Shade: Decodable { let dx: Double; let dy: Double; let opacity: Double }
        struct Base: Decodable { let dy: Double; let mix: Double }
        let blur: Double
        let gloss: Gloss
        let shade: Shade
        let base: Base
    }
    struct Sticker: Decodable {
        struct Shadow: Decodable { let blur: Double; let dy: Double; let colour: String; let opacity: Double }
        let edge: Double
        let shadow: Shadow
    }
    let glass: Glass
    let bubbly: Bubbly
    let sticker: Sticker
}

/// An element's own paint, as its drawing gives it, inherited down the tree as SVG does.
struct Paint: Decodable {
    let fill: String?
    let stroke: String?
    let sw: Double?
    let fo: Double?
    let so: Double?
    let cap: String?
    let join: String?
    let nss: Bool?
}

/// A group or a shape of a drawing.
struct Node: Decodable {
    /// Its index in the drawing, which a move's tracks name.
    let n: Int
    /// A shape's outline: 0 x y (move), 1 x y (line), 2 x1 y1 x2 y2 x y (cubic curve), 3 (close).
    let d: [Double]?
    let kids: [Node]?
    /// Its own transform, [a, b, c, d, e, f].
    let m: [Double]?
    /// A clip on it, as an outline in its own grid.
    let clip: [Double]?
    let paint: Paint?
    /// Which of a style's parts it is: "bd", "sub", "dt", "circle.dt".
    let parts: [String]?
    let len: Double?
    /// [x, y, width, height].
    let box: [Double]?
}

struct Drawing: Decodable {
    let kids: [Node]
    let count: Int
}

/// A track's channels at each keyframe; one left out stays at rest.
struct Frames: Decodable {
    let x: [Double]?
    let y: [Double]?
    let r: [Double]?
    let k: [Double]?
    let sx: [Double]?
    let sy: [Double]?
    let o: [Double]?
    let t: [Double]?
}

struct Track: Decodable {
    /// The parts it moves, by index; -1 is the whole icon.
    let nodes: [Int]
    /// Its pivot, on the 24 grid.
    let at: [Double]
    /// When it starts after the press, and how long it lasts, in ms.
    let delay: Double
    let dur: Double
    let f: Frames
}

struct Move: Decodable {
    let tracks: [Track]
    /// How long the press lasts, in ms.
    let length: Double
}

/// An icon's sound file, and what tools/'s decoder read back from it.
struct SoundInfo: Decodable {
    let file: String
    let frames: Int
    let rate: Double
    /// Its peak, in dBFS.
    let peak: Double
}

struct IconData: Decodable {
    let id: String
    let name: String
    let flag: Bool?
    /// Its colour in Sticker, until one is given.
    let sticker: String
    let drawing: Drawing
    let move: Move
    /// Its name in Swift (`.bell`).
    let swift: String
    let sound: SoundInfo

    var isFlag: Bool { flag ?? false }
}

/// The icons, read once, the first time one is drawn.
final class IconLibrary: @unchecked Sendable {
    static let shared = IconLibrary()

    let set: IconSet
    private let byId: [String: IconData]

    private init() {
        guard let url = Bundle.module.url(forResource: "icons", withExtension: "json") else {
            fatalError("builderstack: Resources/icons.json is missing; run `pnpm bs swift` before building the package")
        }
        do {
            set = try JSONDecoder().decode(IconSet.self, from: Data(contentsOf: url))
        } catch {
            fatalError("builderstack: Resources/icons.json can't be read: \(error)")
        }
        var map: [String: IconData] = [:]
        for icon in set.icons { map[icon.id] = icon }
        byId = map
    }

    func icon(_ id: String) -> IconData? { byId[id] }

    /// Paid icons an app carries (PBI-028), read the first time each is drawn, by bundle and id; their sounds by id (a
    /// paid id is never a free one's). Drawn from the main thread, but a lock keeps it safe from any.
    private let lock = NSLock()
    private var bundled: [String: IconData] = [:]
    private var bundledSounds: [String: URL] = [:]

    /// An icon by its name: the package's own, or one an app's bundle carries.
    func icon(_ name: BuilderstackIcon.Name) -> IconData? {
        guard let path = name.bundlePath else { return byId[name.id] }
        let key = path + "\u{0}" + name.id
        lock.lock()
        defer { lock.unlock() }
        if let d = bundled[key] { return d }
        guard let bundle = Bundle(path: path),
              let url = Self.appFile(name.id, "json", in: bundle),
              let data = try? Data(contentsOf: url),
              let d = try? JSONDecoder().decode(IconData.self, from: data),
              d.id == name.id
        else { return nil }
        bundled[key] = d
        if let sound = Self.appFile((d.sound.file as NSString).deletingPathExtension, "caf", in: bundle) { bundledSounds[d.id] = sound }
        return d
    }

    /// One of an app's paid icon files: in its `builderstack` folder (a folder reference in Xcode), or at its root (a
    /// group, which Xcode flattens).
    static func appFile(_ name: String, _ ext: String, in bundle: Bundle) -> URL? {
        bundle.url(forResource: name, withExtension: ext, subdirectory: "builderstack") ?? bundle.url(forResource: name, withExtension: ext)
    }

    func look(_ variant: IconVariant) -> Look {
        guard let look = set.looks[variant.rawValue] else { fatalError("builderstack: no style \(variant.rawValue) in icons.json") }
        return look
    }

    /// Where an icon's sound file is: the app's, for a paid icon it carries, or the package's.
    func soundURL(_ icon: IconData) -> URL? {
        lock.lock()
        let own = bundledSounds[icon.id]
        lock.unlock()
        if let own { return own }
        let name = (icon.sound.file as NSString).deletingPathExtension
        return Bundle.module.url(forResource: name, withExtension: "caf", subdirectory: "Sounds")
    }
}
