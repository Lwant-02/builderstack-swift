// How an icon is drawn (PBI-011): its drawing, from core's description, in a style, at a moment of its press, into a
// SwiftUI GraphicsContext. Paint is inherited down the tree as SVG does, and a style's parts override an element's own
// paint, as the web's CSS does. A cut-out detail erases what was drawn before it, as the standalone SVG cuts it out.
// Glass's, Bubbly's and Sticker's effects are drawn with SwiftUI's own blurs, offsets and blend modes from core's
// numbers (NATIVE_EFFECTS): close to the web's filters, not the same pixels.
//
// Every path is drawn in points with the context left untransformed, so a stroke scales with its part as SVG's does
// (it's stroked on the part's own grid, then moved) and every blur is in points.

import SwiftUI

/// A paint: none, the icon colour, a cut-out, or a colour of its own.
enum Ink: Equatable {
    case none
    case fg
    case cut
    case rgb(Double, Double, Double)

    init(_ s: String) {
        switch s {
        case "none": self = .none
        case "fg", "currentColor": self = .fg
        case "cut": self = .cut
        default: self = Ink.hex(s) ?? .none
        }
    }

    /// A #rrggbb colour.
    static func hex(_ s: String) -> Ink? {
        var t = s.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("#") else { return nil }
        t.removeFirst()
        if t.count == 3 { t = t.map { "\($0)\($0)" }.joined() }
        guard t.count == 6, let v = UInt32(t, radix: 16) else { return nil }
        return .rgb(Double((v >> 16) & 0xff) / 255, Double((v >> 8) & 0xff) / 255, Double(v & 0xff) / 255)
    }

    var color: Color? {
        if case let .rgb(r, g, b) = self { return Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
        return nil
    }
}

/// An element's paint once inherited and styled.
struct Computed {
    var fill: Ink = .none
    var stroke: Ink = .fg
    var sw: Double
    var fo: Double = 1
    var so: Double = 1
    var cap: CGLineCap = .round
    var join: CGLineJoin = .round
    var nss = false
    var trim: Double?

    /// An element's own paint, over what it inherits.
    mutating func apply(_ p: Paint) {
        if let v = p.fill { fill = Ink(v) }
        if let v = p.stroke { stroke = Ink(v) }
        if let v = p.sw { sw = v }
        if let v = p.fo { fo = v }
        if let v = p.so { so = v }
        if let v = p.cap { cap = v == "butt" ? .butt : v == "square" ? .square : .round }
        if let v = p.join { join = v == "miter" ? .miter : v == "bevel" ? .bevel : .round }
        if p.nss == true { nss = true }
    }

    /// A style's paint for a part, over the element's own.
    mutating func apply(_ p: PartPaint) {
        if let v = p.fill { fill = Ink(v) }
        if let v = p.stroke { stroke = Ink(v) }
        if let v = p.sw { sw = v }
        if let v = p.fo { fo = v }
        if let v = p.so { so = v }
    }
}

/// One shape of the drawing, ready to draw: its outline on its own grid, how it's moved onto the screen, its paint.
struct Item {
    let node: Node
    let path: Path
    /// Its own grid to the icon's 24 grid (its transforms, its parents' and the press's), then to points.
    let grid: CGAffineTransform
    let toPoints: CGAffineTransform
    let paint: Computed
    let dash: [Double]?
    let glass: Bool
    let opacity: Double
    /// Clips on it or round it, in points.
    let clips: [Path]
    /// Which of the drawing's top-level elements it's inside.
    let top: Int
}

extension Path {
    /// An outline from core: 0 x y (move), 1 x y (line), 2 x1 y1 x2 y2 x y (cubic curve), 3 (close).
    init(outline o: [Double]) {
        self.init()
        var i = 0
        while i < o.count {
            switch Int(o[i]) {
            case 0 where i + 2 < o.count:
                move(to: CGPoint(x: o[i + 1], y: o[i + 2])); i += 3
            case 1 where i + 2 < o.count:
                addLine(to: CGPoint(x: o[i + 1], y: o[i + 2])); i += 3
            case 2 where i + 6 < o.count:
                addCurve(to: CGPoint(x: o[i + 5], y: o[i + 6]), control1: CGPoint(x: o[i + 1], y: o[i + 2]), control2: CGPoint(x: o[i + 3], y: o[i + 4])); i += 7
            case 3:
                closeSubpath(); i += 1
            default:
                i = o.count
            }
        }
    }
}

struct IconRenderer {
    let icon: IconData
    let look: Look
    let effects: Effects
    let variant: IconVariant
    /// The icon colour.
    let colour: GraphicsContext.Shading
    let pose: Pose
    /// Points per grid unit, and where the grid's corner is, in points.
    let scale: CGFloat
    let origin: CGPoint

    var toPoints: CGAffineTransform {
        CGAffineTransform(scaleX: scale, y: scale).concatenating(CGAffineTransform(translationX: origin.x, y: origin.y))
    }

    /// The drawing's shapes in the order they're drawn.
    func items() -> [Item] {
        var out: [Item] = []
        let root = Computed(sw: look.sw)
        let whole = pose[-1]
        if let o = whole?.opacity, o <= 0.001 { return [] }
        let rootGrid = whole?.transform ?? .identity
        for (i, k) in icon.drawing.kids.enumerated() {
            walk(k, inherited: root, parentGrid: rootGrid, opacity: whole?.opacity ?? 1, clips: [], glass: false, top: i, into: &out)
        }
        return out
    }

    private func walk(_ node: Node, inherited: Computed, parentGrid: CGAffineTransform, opacity: Double, clips: [Path], glass: Bool, top: Int, into out: inout [Item]) {
        let p = pose[node.n]
        if let o = p?.opacity, o <= 0.001 { return }
        var own = CGAffineTransform.identity
        if let m = node.m, m.count == 6 { own = CGAffineTransform(a: m[0], b: m[1], c: m[2], d: m[3], tx: m[4], ty: m[5]) }
        let grid = (p?.transform ?? .identity).concatenating(own).concatenating(parentGrid)
        var c = inherited
        if let paint = node.paint { c.apply(paint) }
        var dash: [Double]?, isGlass = glass
        if !icon.isFlag {
            for part in node.parts ?? [] {
                guard let pp = look.parts[part] else { continue }
                c.apply(pp)
                if let d = pp.dash { dash = d }
                if pp.glass == true { isGlass = true }
            }
        }
        if let t = p?.trim { c.trim = t }
        var clips = clips
        if let clip = node.clip { clips.append(Path(outline: clip).applying(grid.concatenating(toPoints))) }
        let o = opacity * (p?.opacity ?? 1)
        if let d = node.d {
            out.append(Item(node: node, path: Path(outline: d), grid: grid, toPoints: toPoints, paint: c, dash: dash, glass: isGlass, opacity: o, clips: clips, top: top))
        }
        for k in node.kids ?? [] {
            walk(k, inherited: c, parentGrid: grid, opacity: o, clips: clips, glass: isGlass, top: top, into: &out)
        }
    }

    // ---------- the shapes ----------

    /// An item's stroke as a filled outline in points: stroked on its own grid (so it scales with its part), or on the
    /// icon's grid for a line that keeps its width.
    func strokeOutline(_ it: Item, width: Double, dashed: Bool = true) -> Path {
        var path = it.path
        if let t = it.paint.trim { path = t <= 0 ? Path() : path.trimmedPath(from: 0, to: CGFloat(min(1, t))) }
        var dash: [CGFloat] = []
        if dashed, let d = it.dash, let len = it.node.len, len > 0 { dash = d.map { CGFloat($0 * len) } }
        let style = StrokeStyle(lineWidth: CGFloat(width), lineCap: it.paint.cap, lineJoin: it.paint.join, miterLimit: 4, dash: dash)
        if it.paint.nss { return path.applying(it.grid).strokedPath(style).applying(it.toPoints) }
        return path.strokedPath(style).applying(it.grid.concatenating(it.toPoints))
    }

    func fillOutline(_ it: Item) -> Path { it.path.applying(it.grid.concatenating(it.toPoints)) }

    private func shading(_ ink: Ink) -> GraphicsContext.Shading? {
        switch ink {
        case .none, .cut: return nil
        case .fg: return colour
        case .rgb: return .color(ink.color!)
        }
    }

    private func clipped(_ g: GraphicsContext, _ it: Item) -> GraphicsContext {
        var c = g
        for p in it.clips { c.clip(to: p) }
        c.opacity *= it.opacity
        return c
    }

    /// One shape, as its paint says: its fill, then its line; a cut-out erases.
    func draw(_ it: Item, in g: inout GraphicsContext) {
        var c = clipped(g, it)
        let p = it.paint
        if p.fill != .none {
            let path = fillOutline(it)
            if p.fill == .cut {
                var e = c; e.blendMode = .destinationOut
                e.fill(path, with: .color(.black))
            } else if let s = shading(p.fill) {
                var f = c; f.opacity *= p.fo
                f.fill(path, with: s)
            }
        }
        if p.stroke != .none, p.sw > 0 {
            let path = strokeOutline(it, width: p.sw)
            if p.stroke == .cut {
                c.blendMode = .destinationOut
                c.fill(path, with: .color(.black))
            } else if let s = shading(p.stroke) {
                c.opacity *= p.so
                c.fill(path, with: s)
            }
        }
    }

    /// A shape's silhouette in one shading, opaque, grown by `grow` grid units all round (a cut-out is drawn, as the web
    /// paints it, so it counts).
    func silhouette(_ it: Item, _ s: GraphicsContext.Shading, grow: Double = 0, in g: inout GraphicsContext) {
        var c = g
        for p in it.clips { c.clip(to: p) }
        c.opacity *= it.opacity
        let p = it.paint
        if p.fill != .none { c.fill(fillOutline(it), with: s) }
        let width = (p.stroke != .none ? p.sw : 0) + 2 * grow
        if width > 0 { c.fill(strokeOutline(it, width: width, dashed: grow == 0), with: s) }
    }

    // ---------- the whole icon ----------

    func render(in g: inout GraphicsContext) {
        let all = items()
        let effect = icon.isFlag ? "" : look.effect ?? ""
        switch effect {
        case "sticker": sticker(all, in: &g)
        case "bubbly": bubbly(all, in: &g)
        default: g.drawLayer { l in drawAll(all, in: &l) }
        }
    }

    private func drawAll(_ all: [Item], in g: inout GraphicsContext) {
        for it in all {
            if it.glass && !icon.isFlag { glass(it, in: &g) } else { draw(it, in: &g) }
        }
    }

    private var px: Double { Double(scale) }

    /// Glass on a body: its paint faded by a gradient across its box, and a white shine along its upper inside edge.
    private func glass(_ it: Item, in g: inout GraphicsContext) {
        let e = effects.glass
        g.drawLayer { l in
            draw(it, in: &l)
            // the shine: the body shrunk a little and blurred, less itself moved down and right
            var shine = l
            shine.opacity = e.opacity
            shine.drawLayer { s in
                s.drawLayer { a in
                    a.addFilter(.blur(radius: CGFloat(e.blur * px)))
                    eroded(it, by: e.erode, in: &a)
                }
                s.blendMode = .destinationOut
                s.drawLayer { b in
                    b.addFilter(.blur(radius: CGFloat(e.blur * px)))
                    b.translateBy(x: CGFloat(e.dx * px), y: CGFloat(e.dy * px))
                    eroded(it, by: e.erode, in: &b)
                }
            }
            // the frost: everything in the layer faded from a third at its top left to whole at its bottom right, across
            // the body's box (the web's mask, in the box's own units)
            guard let box = it.node.box, box.count == 4 else { return }
            let w = max(box[2], 0.001), h = max(box[3], 0.001)
            let unit = CGAffineTransform(scaleX: w, y: h).concatenating(CGAffineTransform(translationX: box[0], y: box[1]))
            let toScreen = unit.concatenating(it.grid).concatenating(it.toPoints)
            var m = l
            m.blendMode = .destinationIn
            m.transform = toScreen
            let grad = Gradient(stops: [
                .init(color: .black.opacity(e.gradient.alphaFrom), location: 0),
                .init(color: .black.opacity(e.gradient.alphaTo), location: 1),
            ])
            m.fill(Path(CGRect(x: -0.1, y: -0.1, width: 1.2, height: 1.2)), with: .linearGradient(
                grad,
                startPoint: CGPoint(x: e.gradient.from[0], y: e.gradient.from[1]),
                endPoint: CGPoint(x: e.gradient.to[0], y: e.gradient.to[1])
            ))
        }
    }

    /// A shape's silhouette, white, shrunk by `by` grid units (its own line counted): the web's erode.
    private func eroded(_ it: Item, by: Double, in g: inout GraphicsContext) {
        silhouette(it, .color(.white), in: &g)
        let lineHalf = it.paint.stroke != .none ? it.paint.sw / 2 : 0
        let band = 2 * max(0, by - lineHalf)
        guard band > 0 else { return }
        var e = g
        e.blendMode = .destinationOut
        if it.paint.fill == .none {
            // a line alone: its band is narrower than the erode, so nothing of it is left
            e.fill(strokeOutline(it, width: it.paint.sw + 0.01, dashed: false), with: .color(.black))
        } else {
            e.fill(strokeOutline(it, width: band, dashed: false), with: .color(.black))
        }
    }

    /// Bubbly: a base of the drawing's own colour, darker, under it; each top-level part with a gloss along its upper
    /// edge and a shade along its lower one.
    private func bubbly(_ all: [Item], in g: inout GraphicsContext) {
        let e = effects.bubbly
        g.drawLayer { root in
            // the base, a point lower
            var base = root
            base.translateBy(x: 0, y: CGFloat(e.base.dy))
            base.drawLayer { b in
                for it in all { silhouette(it, colour, in: &b) }
                b.blendMode = .sourceAtop
                b.fill(Path(CGRect(x: -10_000, y: -10_000, width: 20_000, height: 20_000)), with: .color(.black.opacity(1 - e.base.mix)))
            }
            let tops = Dictionary(grouping: all, by: { $0.top }).sorted { $0.key < $1.key }
            for (_, part) in tops {
                root.drawLayer { k in
                    drawAll(part, in: &k)
                    edge(part, dx: e.shade.dx, dy: e.shade.dy, glossBlur: 0, colour: .black, opacity: e.shade.opacity, in: &k)
                    edge(part, dx: e.gloss.dx, dy: e.gloss.dy, glossBlur: e.gloss.blur, colour: .white, opacity: e.gloss.opacity, in: &k)
                }
            }
        }
    }

    /// Where a part isn't under its own blur moved by (dx, dy): a band along the edge the move leaves bare (moved down,
    /// the upper edge; moved up, the lower), in a colour, kept inside the part.
    private func edge(_ part: [Item], dx: Double, dy: Double, glossBlur: Double, colour c: Color, opacity: Double, in g: inout GraphicsContext) {
        let blur = effects.bubbly.blur
        var layer = g
        layer.opacity = opacity
        layer.blendMode = .sourceAtop
        layer.drawLayer { band in
            if glossBlur > 0 { band.addFilter(.blur(radius: CGFloat(glossBlur * px))) }
            band.drawLayer { a in
                for it in part { silhouette(it, .color(c), in: &a) }
                a.blendMode = .destinationOut
                a.drawLayer { moved in
                    moved.addFilter(.blur(radius: CGFloat(blur * px)))
                    moved.translateBy(x: CGFloat(dx * px), y: CGFloat(dy * px))
                    for it in part { silhouette(it, .color(.black), in: &moved) }
                }
            }
        }
    }

    /// Sticker: the whole drawing inside a white edge, with a soft shadow under it.
    private func sticker(_ all: [Item], in g: inout GraphicsContext) {
        let e = effects.sticker
        let shadow = Ink.hex(e.shadow.colour)?.color ?? .black
        var s = g
        s.opacity = e.shadow.opacity
        s.drawLayer { l in
            l.addFilter(.blur(radius: CGFloat(e.shadow.blur * px)))
            l.translateBy(x: 0, y: CGFloat(e.shadow.dy * px))
            for it in all { silhouette(it, .color(shadow), grow: e.edge, in: &l) }
        }
        g.drawLayer { l in for it in all { silhouette(it, .color(.white), grow: e.edge, in: &l) } }
        g.drawLayer { l in drawAll(all, in: &l) }
    }
}
