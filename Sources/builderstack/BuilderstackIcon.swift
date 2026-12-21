// One icon (PBI-011): `BuilderstackIcon(.bell)`; a paid icon an app carries (PBI-028), `BuilderstackIcon(bundled:
// "crown")`, read from the `crown.json` and `crown.caf` that `builderstack add` wrote into the app's bundle. It draws in the theme around it (`.iconVariant`, `.iconSize`,
// `.iconColor` or the foreground style). A tap or click on it plays its press: its move, and its sound if the theme has
// it on (`.iconSound()`). Inside a Button, pass the button's own value as `trigger`, as SwiftUI's
// `symbolEffect(value:)` works, and the icon adds no gesture of its own, so the button keeps its tap, focus and keys.
// Hover, with `.iconHover(true)` where there's a pointer, plays the move with no sound. Under Reduce motion nothing moves
// and the sound still plays. Without a label it's hidden from VoiceOver; with one it's an image with that name.

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public struct BuilderstackIcon: View {
    /// An icon's name: `.bell`, `.heart`, one for each free icon (Generated/Icons.swift). A name that isn't one doesn't
    /// compile.
    public struct Name: Hashable, Sendable, CustomStringConvertible {
        /// Its id, as icons/ and every other platform name it (`arrow-up-right`).
        public let id: String
        /// The bundle a paid icon's files are in (PBI-028), by its path; nil for the package's own free icons.
        let bundlePath: String?
        init(_ id: String) { self.id = id; self.bundlePath = nil }
        init(bundled id: String, in bundle: Bundle) { self.id = id; self.bundlePath = bundle.bundlePath }
        public var description: String { id }
    }

    let name: Name
    let label: String?
    let trigger: Trigger?

    /// An icon that plays its press when it's tapped or clicked.
    /// - Parameters:
    ///   - label: what it means, for VoiceOver. Without one it's decorative and hidden.
    public init(_ name: Name, label: String? = nil) {
        self.name = name
        self.label = label
        self.trigger = nil
    }

    /// A paid icon the app carries (PBI-028): `<id>.json` and `<id>.caf` in `bundle`, in a `builderstack` folder or at
    /// its root, as `builderstack add <id> --platform swift` wrote them. Draws nothing if they aren't there.
    public init(bundled id: String, bundle: Bundle = .main, label: String? = nil) {
        self.name = Name(bundled: id, in: bundle)
        self.label = label
        self.trigger = nil
    }

    /// A paid icon the app carries, played each time `trigger` changes, for an icon inside a Button.
    public init<V: Equatable>(bundled id: String, bundle: Bundle = .main, label: String? = nil, trigger: V) {
        self.name = Name(bundled: id, in: bundle)
        self.label = label
        self.trigger = Trigger(trigger)
    }

    /// An icon that plays its press each time `trigger` changes, and adds no gesture of its own: for an icon inside a
    /// Button, given the value the button changes.
    public init<V: Equatable>(_ name: Name, label: String? = nil, trigger: V) {
        self.name = name
        self.label = label
        self.trigger = Trigger(trigger)
    }

    @Environment(\.iconVariant) private var variant
    @Environment(\.iconSize) private var size
    @Environment(\.iconSound) private var sound
    @Environment(\.iconHover) private var hover
    @Environment(\.iconColor) private var color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clock = PressClock()
    @State private var midX: CGFloat = 0

    public var body: some View {
        if let icon = IconLibrary.shared.icon(name) {
            Color.clear
                .frame(width: size, height: size)
                .overlay(
                    TimelineView(.animation(minimumInterval: nil, paused: clock.started == nil)) { timeline in
                        IconCanvas(icon: icon, variant: variant, color: color, size: size, elapsed: clock.elapsed(at: timeline.date))
                    }
                    .allowsHitTesting(false)
                )
                .contentShape(Rectangle())
                .background(GeometryReader { proxy in
                    Color.clear
                        .onAppear { midX = proxy.frame(in: .global).midX }
                        .onChange(of: proxy.frame(in: .global).midX) { midX = $0 }
                })
                .modifier(Tap(enabled: trigger == nil) { press(icon, hover: false) })
                .onHover { inside in if hover && inside { press(icon, hover: true) } }
                .onChange(of: trigger) { _ in press(icon, hover: false) }
                .modifier(Accessible(label: label))
        } else {
            Color.clear.frame(width: size, height: size).accessibilityHidden(true)
        }
    }

    private func press(_ icon: IconData, hover: Bool) {
        let plan = PressPlan(sound: sound, reduceMotion: reduceMotion, hover: hover)
        if plan.sounds { SoundPlayer.shared.play(icon, pan: panFor(midX: midX, width: Self.screenWidth)) }
        guard plan.moves else { return }
        let length = Motion.length(icon, variant, squish: IconLibrary.shared.set.squish)
        let now = Date()
        clock.start(at: now, length: length)
        // the clock stops once the press is over, so a still icon draws nothing more
        DispatchQueue.main.asyncAfter(deadline: .now() + length / 1000 + 0.05) {
            if clock.started == now { clock.stop() }
        }
    }

    private static var screenWidth: CGFloat {
        #if os(iOS)
        return UIScreen.main.bounds.width
        #elseif os(macOS)
        return NSApp?.keyWindow?.frame.width ?? NSScreen.main?.frame.width ?? 0
        #else
        return 0
        #endif
    }
}

/// A value whose change plays a press: any Equatable, as `symbolEffect(value:)` takes.
struct Trigger: Equatable {
    let value: Any
    let equals: (Any) -> Bool

    init<V: Equatable>(_ v: V) {
        value = v
        equals = { ($0 as? V) == v }
    }

    static func == (a: Trigger, b: Trigger) -> Bool { a.equals(b.value) }
}

private struct Tap: ViewModifier {
    let enabled: Bool
    let action: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled { content.simultaneousGesture(TapGesture().onEnded { action() }) } else { content }
    }
}

private struct Accessible: ViewModifier {
    let label: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let label {
            content.accessibilityElement(children: .ignore).accessibilityLabel(Text(label)).accessibilityAddTraits(.isImage)
        } else {
            content.accessibilityHidden(true)
        }
    }
}

/// An icon drawn at a moment of its press (nil: at rest), with room round it for a move that leaves the grid. The view
/// is the icon's size; the canvas is twice that, centred on it, and draws over its edges.
struct IconCanvas: View {
    let icon: IconData
    let variant: IconVariant
    let color: Color?
    let size: CGFloat
    let elapsed: Double?

    /// The room on each side, in shares of the icon's size.
    static let margin: CGFloat = 0.5

    var body: some View {
        let pad = size * Self.margin
        Canvas { context, _ in
            Self.renderer(icon: icon, variant: variant, color: color, size: size, origin: CGPoint(x: pad, y: pad), elapsed: elapsed).render(in: &context)
        }
        .frame(width: size + 2 * pad, height: size + 2 * pad)
    }

    static func renderer(icon: IconData, variant: IconVariant, color: Color?, size: CGFloat, origin: CGPoint, elapsed: Double?) -> IconRenderer {
        let lib = IconLibrary.shared
        let pose = elapsed.map { Motion.pose(Motion.tracks(icon, variant, squish: lib.set.squish), frames: lib.set.frames, elapsed: $0) } ?? .rest
        let shading: GraphicsContext.Shading
        if let color {
            shading = .color(color)
        } else if variant == .sticker, !icon.isFlag, let own = Ink.hex(icon.sticker)?.color {
            shading = .color(own)
        } else {
            shading = .foreground
        }
        return IconRenderer(icon: icon, look: lib.look(variant), effects: lib.set.effects, variant: variant, colour: shading, pose: pose, scale: size / 24, origin: origin)
    }
}
