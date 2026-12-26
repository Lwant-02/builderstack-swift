// swift-tools-version:5.9
// builderstack's icons for SwiftUI on iOS and macOS (PBI-011): each icon drawn natively from core's description of it,
// its press move played on a TimelineView and its own sound from a small file. Its data, sounds and names are generated
// from icons/ by `pnpm bs swift` (never edited by hand); run that before `swift build`.

import PackageDescription

let package = Package(
    name: "builderstack",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "builderstack", targets: ["builderstack"]),
        .executable(name: "builderstack-lab", targets: ["builderstack-lab"]),
    ],
    targets: [
        .target(
            name: "builderstack",
            resources: [.copy("Resources/icons.json"), .copy("Resources/Sounds")]
        ),
        // every free icon in every style, the press, hover, sound, a size and a colour, on a Mac: `swift run builderstack-lab`
        .executableTarget(name: "builderstack-lab", dependencies: ["builderstack"]),
        .testTarget(name: "builderstackTests", dependencies: ["builderstack"]),
    ]
)
