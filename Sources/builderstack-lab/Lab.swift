// The lab (PBI-011): every free icon in every style, to press, hover and hear, at a size and in a colour, on a Mac with
// Swift alone: `swift run builderstack-lab` in packages/swift (after `pnpm bs swift`). Its weight is the
// package's, not an app's.

#if os(macOS)
import AppKit
import SwiftUI
import builderstack

@main
struct Lab: App {
    init() {
        // run from a terminal, the lab is still a window in front with a place in the Dock
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        WindowGroup("builderstack lab") { LabView().frame(minWidth: 760, minHeight: 560) }
    }
}

struct LabView: View {
    @State private var variant: IconVariant = .linear
    @State private var size: CGFloat = 32
    @State private var sound = true
    @State private var hover = false
    @State private var tint = false
    @State private var flags = false
    @State private var presses = 0

    private var names: [BuilderstackIcon.Name] {
        let flagIds = BuilderstackIcon.Name.all.filter { $0.id.hasPrefix("flag-") }
        return flags ? flagIds : BuilderstackIcon.Name.all.filter { !$0.id.hasPrefix("flag-") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                Picker("Style", selection: $variant) {
                    ForEach(IconVariant.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .frame(width: 180)
                Slider(value: $size, in: 16...96) { Text("Size \(Int(size))") }.frame(width: 200)
                Toggle("Sound", isOn: $sound)
                Toggle("Hover", isOn: $hover)
                Toggle("Orange", isOn: $tint)
                Toggle("Flags", isOn: $flags)
            }
            HStack(spacing: 12) {
                Button { presses += 1 } label: {
                    Label { Text("A button: press it") } icon: { BuilderstackIcon(.bell, label: "Notifications", trigger: presses) }
                }
                Text("Every icon plays its press on a click; Reduce motion stills them; Sticker colours each its own.")
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: size + 28), spacing: 14)], spacing: 18) {
                    ForEach(names, id: \.self) { name in
                        VStack(spacing: 6) {
                            BuilderstackIcon(name, label: name.id)
                            Text(name.id).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .help(name.id)
                    }
                }
                .padding(20)
            }
        }
        .padding(16)
        .iconVariant(variant)
        .iconSize(size)
        .iconSound(sound)
        .iconHover(hover)
        .iconColor(tint ? .orange : nil)
    }
}
#else
@main
enum Lab {
    static func main() { print("The lab runs on a Mac: swift run builderstack-lab") }
}
#endif
