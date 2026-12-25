// The drawing (PBI-011): every free icon draws in every style with ink in it and none past the grid's margin, and,
// given BUILDERSTACK_SHEETS (a folder), a contact sheet per style and a strip of each press, as PNGs, for the owner to
// look at.
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import builderstack

final class RenderTests: XCTestCase {
    /// Pixels a grid unit is, in these renders.
    static let scale: CGFloat = 2

    @MainActor
    private func render(_ icon: IconData, _ v: IconVariant, size: CGFloat = 24, elapsed: Double? = nil) -> CGImage? {
        let view = IconCanvas(icon: icon, variant: v, color: nil, size: size, elapsed: elapsed)
            .environment(\.colorScheme, .light)
        let r = ImageRenderer(content: view)
        r.scale = Self.scale
        return r.cgImage
    }

    /// An image's pixels, RGBA, premultiplied.
    private func pixels(_ img: CGImage) -> [UInt8] {
        let w = img.width, h = img.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        data.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return data
    }

    @MainActor
    func testEveryIconDrawsInEveryStyleInsideItsMargin() throws {
        let lib = IconLibrary.shared
        let size: CGFloat = 24, unit = size / 24 * Self.scale, pad = size * IconCanvas.margin * Self.scale
        // ink may reach 3 grid units past the grid (a line's width, Sticker's edge, Bubbly's base), and no further
        let reach = 3 * unit
        for v in IconVariant.allCases {
            for icon in lib.set.icons {
                let img = try XCTUnwrap(render(icon, v, size: size), "\(icon.id) in \(v)")
                let px = pixels(img), w = img.width, h = img.height
                var inside = 0, outside = 0
                for y in 0..<h {
                    for x in 0..<w where px[(y * w + x) * 4 + 3] > 25 {
                        let fx = CGFloat(x) + 0.5, fy = CGFloat(y) + 0.5
                        let inGrid = fx >= pad && fx <= pad + 24 * unit && fy >= pad && fy <= pad + 24 * unit
                        let inMargin = fx >= pad - reach && fx <= pad + 24 * unit + reach && fy >= pad - reach && fy <= pad + 24 * unit + reach
                        if inGrid { inside += 1 } else if !inMargin { outside += 1 }
                    }
                }
                XCTAssertGreaterThan(inside, 20, "\(icon.id) in \(v) has ink")
                XCTAssertEqual(outside, 0, "\(icon.id) in \(v) has no ink past the grid's margin")
            }
        }
    }

    @MainActor
    func testAPressMovesTheDrawingAndEndsWhereItStarted() throws {
        let lib = IconLibrary.shared, bell = try XCTUnwrap(lib.icon("bell"))
        let rest = pixels(try XCTUnwrap(render(bell, .linear)))
        let mid = pixels(try XCTUnwrap(render(bell, .linear, elapsed: 120)))
        let end = pixels(try XCTUnwrap(render(bell, .linear, elapsed: bell.move.length)))
        XCTAssertNotEqual(rest, mid, "the bell swings")
        XCTAssertEqual(rest, end, "and ends at rest")
    }

    @MainActor
    func testTheSheets() throws {
        guard let dir = ProcessInfo.processInfo.environment["BUILDERSTACK_SHEETS"], !dir.isEmpty else {
            throw XCTSkip("set BUILDERSTACK_SHEETS to a folder to write the contact sheets and press strips")
        }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let lib = IconLibrary.shared, size: CGFloat = 32
        // a contact sheet per style: every free icon
        for v in IconVariant.allCases {
            let cells = try lib.set.icons.map { try XCTUnwrap(render($0, v, size: size)) }
            try write(sheet(cells, columns: 20), to: out.appendingPathComponent("sheet-\(v.rawValue).png"))
        }
        // a strip of each icon's press, in Linear and in Bubbly (its squish): twelve moments from its start to its end
        for v in [IconVariant.linear, .bubbly] {
            var cells: [CGImage] = []
            for icon in lib.set.icons where !icon.isFlag {
                let length = Motion.length(icon, v, squish: lib.set.squish)
                for i in 0..<12 { cells.append(try XCTUnwrap(render(icon, v, size: size, elapsed: length * Double(i) / 11))) }
            }
            try write(sheet(cells, columns: 12), to: out.appendingPathComponent("press-\(v.rawValue).png"))
        }
    }

    /// Images in a grid on white.
    private func sheet(_ cells: [CGImage], columns: Int) -> CGImage {
        let cw = cells.first?.width ?? 1, ch = cells.first?.height ?? 1
        let rows = (cells.count + columns - 1) / columns
        let ctx = CGContext(data: nil, width: cw * columns, height: ch * rows, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cw * columns, height: ch * rows))
        for (i, img) in cells.enumerated() {
            let x = (i % columns) * cw, y = (rows - 1 - i / columns) * ch
            ctx.draw(img, in: CGRect(x: x, y: y, width: cw, height: ch))
        }
        return ctx.makeImage()!
    }

    private func write(_ img: CGImage, to url: URL) throws {
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, img, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest), "wrote \(url.lastPathComponent)")
    }
}
