// The press move (PBI-011): core's keyframes played at a moment of the press. Each track is sampled between its two
// nearest keyframes, as the web's linear keyframes are; tracks on one part add (the web's `composite: "add"`: the part's
// own transform, then each track's, in order); a blink's opacity replaces; a drawn-in stroke is trimmed. Before a track
// starts and after it ends it does nothing, and every track ends at rest.

import CoreGraphics
import Foundation

/// What the move does to one part at a moment.
struct PartPose: Equatable {
    /// The tracks' transforms, on the 24 grid, applied after the part's own.
    var transform: CGAffineTransform = .identity
    /// Its opacity, where a blink sets it.
    var opacity: Double?
    /// How much of its stroke is drawn, where a stroke draws itself in.
    var trim: Double?

    var isRest: Bool {
        transform.isNearlyIdentity && (opacity ?? 1) >= 1 - 1e-6 && (trim ?? 1) >= 1 - 1e-6
    }
}

extension CGAffineTransform {
    var isNearlyIdentity: Bool {
        abs(a - 1) < 1e-6 && abs(b) < 1e-6 && abs(c) < 1e-6 && abs(d - 1) < 1e-6 && abs(tx) < 1e-6 && abs(ty) < 1e-6
    }
}

/// The whole icon's pose at a moment, by part (-1 is the whole icon).
struct Pose {
    var parts: [Int: PartPose] = [:]

    subscript(n: Int) -> PartPose? { parts[n] }
    static let rest = Pose()
}

enum Motion {
    /// The tracks a press plays in a style: the icon's own, and Bubbly's squish after them (core's pressTracks).
    static func tracks(_ icon: IconData, _ variant: IconVariant, squish: Track) -> [Track] {
        variant == .bubbly ? icon.move.tracks + [squish] : icon.move.tracks
    }

    /// How long a press lasts in a style, in ms: its last track's end.
    static func length(_ icon: IconData, _ variant: IconVariant, squish: Track) -> Double {
        tracks(icon, variant, squish: squish).map { $0.delay + $0.dur }.max() ?? 0
    }

    /// A channel's value at a position between keyframes (0 to frames - 1), or nil where the track leaves it at rest.
    static func sample(_ values: [Double]?, _ at: Double) -> Double? {
        guard let v = values, !v.isEmpty else { return nil }
        let i = max(0, min(Double(v.count - 1), at))
        let lo = Int(i.rounded(.down)), hi = min(v.count - 1, lo + 1), f = i - Double(lo)
        return v[lo] + (v[hi] - v[lo]) * f
    }

    /// A track's transform at a position: translate(x + pivot) rotate(r) skewY(k) scale(sx, sy) translate(-pivot), as the
    /// web writes each keyframe.
    static func transform(_ tr: Track, _ at: Double) -> CGAffineTransform {
        let ax = tr.at.count > 0 ? tr.at[0] : 12, ay = tr.at.count > 1 ? tr.at[1] : 12
        let x = sample(tr.f.x, at) ?? 0, y = sample(tr.f.y, at) ?? 0
        let r = (sample(tr.f.r, at) ?? 0) * .pi / 180, k = (sample(tr.f.k, at) ?? 0) * .pi / 180
        let sx = sample(tr.f.sx, at) ?? 1, sy = sample(tr.f.sy, at) ?? 1
        // a point goes through the list from its right: back from the pivot, scaled, skewed, turned, then out to the pivot
        return CGAffineTransform(translationX: -ax, y: -ay)
            .concatenating(CGAffineTransform(scaleX: sx, y: sy))
            .concatenating(CGAffineTransform(a: 1, b: tan(k), c: 0, d: 1, tx: 0, ty: 0))
            .concatenating(CGAffineTransform(rotationAngle: r))
            .concatenating(CGAffineTransform(translationX: x + ax, y: y + ay))
    }

    /// The icon's pose `elapsed` ms into a press. A track before its start or after its end does nothing.
    static func pose(_ tracks: [Track], frames: Int, elapsed: Double) -> Pose {
        var pose = Pose()
        for tr in tracks {
            let local = elapsed - tr.delay
            guard local >= 0, local < tr.dur, tr.dur > 0 else { continue }
            let at = local / tr.dur * Double(frames - 1)
            let m = transform(tr, at), o = sample(tr.f.o, at), t = sample(tr.f.t, at)
            for n in tr.nodes {
                var p = pose.parts[n] ?? PartPose()
                // the tracks add: a later track's transform is applied before an earlier one's, the part's own last
                p.transform = m.concatenating(p.transform)
                if let o { p.opacity = o }
                if let t { p.trim = t }
                pose.parts[n] = p
            }
        }
        return pose
    }
}

/// A press's clock: when it started, and whether it's still playing. A press during a press starts it again.
struct PressClock: Equatable {
    private(set) var started: Date?
    private(set) var length: Double = 0

    /// Starts a press of `length` ms at `now`, from the beginning, whether or not one is playing.
    mutating func start(at now: Date, length: Double) {
        started = now
        self.length = length
    }

    /// How far into the press it is at `now`, in ms; nil when no press is playing.
    func elapsed(at now: Date) -> Double? {
        guard let started else { return nil }
        let ms = now.timeIntervalSince(started) * 1000
        return ms >= 0 && ms < length ? ms : nil
    }

    func isPlaying(at now: Date) -> Bool { elapsed(at: now) != nil }

    mutating func stop() { started = nil }
}

/// What a press does, given the theme: whether the move plays and whether the sound does. Under Reduce motion nothing
/// moves and the sound still plays; with sound off, or for hover, nothing sounds.
struct PressPlan: Equatable {
    let moves: Bool
    let sounds: Bool

    init(sound: Bool, reduceMotion: Bool, hover: Bool) {
        moves = !reduceMotion
        sounds = sound && !hover
    }
}
