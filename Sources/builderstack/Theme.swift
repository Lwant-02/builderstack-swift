// The theme (PBI-011): the style, size, sound, hover and colour, set on any view and reaching every icon inside it, as
// React's provider does. Quiet by default (no sound until `.iconSound()`), hover off by default.

import SwiftUI

/// The ten styles, in the order the site shows them. Every one is free.
public enum IconVariant: String, CaseIterable, Sendable {
    /// A 1.5 line. The everyday default.
    case linear
    /// Solid shapes, for tabs and selected states.
    case bold
    /// Linear drawn a little heavier.
    case outline
    /// A second, lighter tone for the detail.
    case twotone
    /// An outline over a light fill of the same colour.
    case duotone
    /// A soft filled body with a crisp detail.
    case bulk
    /// A line with small gaps, for a hand-made feel.
    case broken
    /// Frosted, see-through shapes with a soft shine.
    case glass
    /// Thick, bright and glossy, like a gummy sweet, and it squishes when pressed.
    case bubbly
    /// Die-cut, in colour: each icon a colour of its own, inside a white edge.
    case sticker
}

private struct VariantKey: EnvironmentKey { static let defaultValue: IconVariant = .linear }
private struct SizeKey: EnvironmentKey { static let defaultValue: CGFloat = 24 }
private struct SoundKey: EnvironmentKey { static let defaultValue = false }
private struct HoverKey: EnvironmentKey { static let defaultValue = false }
private struct ColorKey: EnvironmentKey { static let defaultValue: Color? = nil }

extension EnvironmentValues {
    /// The style icons draw in. Linear by default.
    public var iconVariant: IconVariant {
        get { self[VariantKey.self] }
        set { self[VariantKey.self] = newValue }
    }
    /// The icons' width and height, in points. 24 by default.
    public var iconSize: CGFloat {
        get { self[SizeKey.self] }
        set { self[SizeKey.self] = newValue }
    }
    /// Whether a press plays its sound. Off by default: an icon is quiet until it's turned on. There is one sound
    /// (PBI-030), with no theme or key to pick.
    public var iconSound: Bool {
        get { self[SoundKey.self] }
        set { self[SoundKey.self] = newValue }
    }
    /// Whether a pointer over an icon plays its move, with no sound. Off by default.
    public var iconHover: Bool {
        get { self[HoverKey.self] }
        set { self[HoverKey.self] = newValue }
    }
    /// The icons' colour. Without one, the foreground style around them; in Sticker, each icon's own colour.
    public var iconColor: Color? {
        get { self[ColorKey.self] }
        set { self[ColorKey.self] = newValue }
    }
}

extension View {
    /// The style the icons inside this view draw in.
    public func iconVariant(_ variant: IconVariant) -> some View { environment(\.iconVariant, variant) }
    /// The icons' width and height, in points.
    public func iconSize(_ size: CGFloat) -> some View { environment(\.iconSize, size) }
    /// Whether a press plays its sound; off by default.
    public func iconSound(_ on: Bool = true) -> some View { environment(\.iconSound, on) }
    /// Whether a pointer over an icon plays its move (and no sound), where there's a pointer.
    public func iconHover(_ on: Bool = true) -> some View { environment(\.iconHover, on) }
    /// The icons' colour, in every style, Sticker's too. Without it they take the foreground style.
    public func iconColor(_ color: Color?) -> some View { environment(\.iconColor, color) }
}
