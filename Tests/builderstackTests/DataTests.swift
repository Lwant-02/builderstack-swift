// The package's data (PBI-011): every free icon decodes, every track finds its parts, every move ends at rest, and the
// names are the icons'.
import SwiftUI
import XCTest
@testable import builderstack

final class DataTests: XCTestCase {
    let lib = IconLibrary.shared

    func testEveryFreeIconAndOnlyThem() {
        XCTAssertEqual(lib.set.icons.count, 298, "the free set: 100 icons and 198 flags")
        XCTAssertEqual(lib.set.icons.filter(\.isFlag).count, 198)
        XCTAssertEqual(lib.set.frames, 37, "the web's 37 keyframes")
        XCTAssertEqual(Set(lib.set.icons.map(\.id)).count, 298, "no icon twice")
        XCTAssertEqual(BuilderstackIcon.Name.all.map(\.id), lib.set.icons.map(\.id), "a name for each icon, in the set's order")
        XCTAssertEqual(BuilderstackIcon.Name.bell.id, "bell")
        XCTAssertNotNil(lib.icon("bell"))
        XCTAssertNil(lib.icon("no-such-icon"))
    }

    func testEveryStyleIsThere() {
        for v in IconVariant.allCases {
            XCTAssertNotNil(lib.set.looks[v.rawValue], v.rawValue)
        }
        XCTAssertEqual(lib.set.looks.count, IconVariant.allCases.count, "the package knows every style the data has")
        XCTAssertEqual(lib.look(.bubbly).effect, "bubbly")
        XCTAssertEqual(lib.look(.sticker).effect, "sticker")
        XCTAssertEqual(lib.look(.glass).parts["bd"]?.glass, true)
        let dash = lib.look(.broken).parts["bd"]?.dash ?? []
        XCTAssertFalse(dash.isEmpty, "Broken dashes its bodies")
        XCTAssertEqual(dash.count % 2, 0, "an odd dash list comes doubled, as SVG doubles it")
    }

    private func nodes(_ kids: [Node]) -> [Node] { kids.flatMap { [$0] + nodes($0.kids ?? []) } }

    func testEveryTrackFindsItsParts() {
        for icon in lib.set.icons {
            let ns = Set(nodes(icon.drawing.kids).map(\.n))
            XCTAssertEqual(ns.count, icon.drawing.count, "\(icon.id): every element is a node")
            for tr in icon.move.tracks {
                XCTAssertFalse(tr.nodes.isEmpty, "\(icon.id): a track moves something")
                for n in tr.nodes where n != -1 { XCTAssertTrue(ns.contains(n), "\(icon.id): a track's part \(n) is in the drawing") }
                XCTAssertEqual(tr.at.count, 2)
            }
            XCTAssertNotNil(Ink.hex(icon.sticker), "\(icon.id)'s sticker colour")
        }
    }

    func testEveryMoveEndsAtRest() {
        let squish = lib.set.squish
        for icon in lib.set.icons {
            for v in [IconVariant.linear, .bubbly] {
                let tracks = Motion.tracks(icon, v, squish: squish)
                for tr in tracks {
                    let last = Double(lib.set.frames - 1)
                    // at rest as core's endsAtRest says: back where it started, but a spin may end a whole turn
                    // round, or a turn that brings a symmetric drawing back onto itself (a plus by 180, a sun by 40)
                    for ch in [tr.f.x, tr.f.y, tr.f.k] { XCTAssertEqual(Motion.sample(ch, last) ?? 0, 0, accuracy: 1e-6, "\(icon.id) ends at rest") }
                    for ch in [tr.f.sx, tr.f.sy] { XCTAssertEqual(Motion.sample(ch, last) ?? 1, 1, accuracy: 1e-6, "\(icon.id) ends at rest") }
                    let r = abs(Motion.sample(tr.f.r, last) ?? 0)
                    let turned = r < 1e-6 || r.truncatingRemainder(dividingBy: 360) < 1e-6 || (360 / r).truncatingRemainder(dividingBy: 1) < 1e-6
                    XCTAssertTrue(turned, "\(icon.id): a spin ends a whole or a symmetric turn round, not \(r)°")
                    XCTAssertEqual(Motion.sample(tr.f.o, last) ?? 1, 1, accuracy: 1e-9)
                    XCTAssertEqual(Motion.sample(tr.f.t, last) ?? 1, 1, accuracy: 1e-9)
                }
                let length = Motion.length(icon, v, squish: squish)
                XCTAssertTrue(Motion.pose(tracks, frames: lib.set.frames, elapsed: length).parts.isEmpty, "\(icon.id): nothing moves once the press is over")
                if v == .linear { XCTAssertEqual(length, icon.move.length, accuracy: 0.5, icon.id) }
            }
        }
    }

    func testOutlinesBecomePaths() {
        let p = Path(outline: [0, 2, 2, 1, 10, 2, 2, 10, 4, 10, 8, 2, 10, 3])
        XCTAssertEqual(p.boundingRect.minX, 2, accuracy: 1e-9)
        XCTAssertEqual(p.boundingRect.maxX, 10, accuracy: 1e-9)
        XCTAssertEqual(p.boundingRect.maxY, 10, accuracy: 1e-9)
        // every free icon's every shape has a path with something in it
        for icon in lib.set.icons {
            for node in nodes(icon.drawing.kids) where node.d != nil {
                XCTAssertFalse(Path(outline: node.d!).isEmpty, "\(icon.id): node \(node.n)")
            }
        }
    }
}
