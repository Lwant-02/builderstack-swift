// A paid icon an app carries (PBI-028): `builderstack add` writes `<id>.json` and `<id>.caf` into the app, and
// `BuilderstackIcon(bundled:)` reads them from its bundle, in a `builderstack` folder or at its root, and plays the
// app's sound, never the package's. Tried on a free icon's entry under another id, in a folder made for the test.
import Foundation
import XCTest
@testable import builderstack

final class AppIconTests: XCTestCase {
    /// A folder holding one icon's two files, as an app's bundle would, under `id`.
    private func appBundle(id: String, sub: String?) throws -> Bundle {
        let lib = IconLibrary.shared
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("bs-app-\(UUID().uuidString)")
        let dir = sub.map { root.appendingPathComponent($0) } ?? root
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // bell's entry, as the package holds it, renamed
        let url = Bundle.module.url(forResource: "icons", withExtension: "json")!
        let set = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var entry = (set["icons"] as! [[String: Any]]).first { $0["id"] as? String == "bell" }!
        entry["id"] = id
        var sound = entry["sound"] as! [String: Any]
        sound["file"] = "\(id).caf"
        entry["sound"] = sound
        try JSONSerialization.data(withJSONObject: entry).write(to: dir.appendingPathComponent("\(id).json"))
        let caf = lib.soundURL(lib.icon("bell")!)!
        try FileManager.default.copyItem(at: caf, to: dir.appendingPathComponent("\(id).caf"))
        return Bundle(path: root.path)!
    }

    func testAnAppsIconIsReadFromItsBundleWithItsOwnSound() throws {
        for sub in ["builderstack", nil] as [String?] {
            let id = "paid-\(sub ?? "root")"
            let bundle = try appBundle(id: id, sub: sub)
            let name = BuilderstackIcon.Name(bundled: id, in: bundle)
            let icon = try XCTUnwrap(IconLibrary.shared.icon(name), sub ?? "root")
            XCTAssertEqual(icon.id, id)
            XCTAssertEqual(icon.drawing.count, IconLibrary.shared.icon("bell")!.drawing.count)
            let sound = try XCTUnwrap(IconLibrary.shared.soundURL(icon))
            XCTAssertTrue(sound.path.hasPrefix(bundle.bundlePath), "the app's sound, not the package's")
        }
    }

    func testAMissingOrMismatchedFileDrawsNothing() throws {
        let bundle = try appBundle(id: "paid-one", sub: "builderstack")
        XCTAssertNil(IconLibrary.shared.icon(BuilderstackIcon.Name(bundled: "paid-two", in: bundle)))
        XCTAssertNil(IconLibrary.shared.icon(BuilderstackIcon.Name(bundled: "bell", in: bundle)), "a free name isn't read from the app")
        // a package name still finds the package's icon
        XCTAssertEqual(IconLibrary.shared.icon(BuilderstackIcon.Name.bell)?.id, "bell")
    }

    func testTheViewTakesAnAppsIcon() {
        _ = BuilderstackIcon(bundled: "crown")
        _ = BuilderstackIcon(bundled: "crown", bundle: .main, label: "Crown", trigger: 1)
    }
}
