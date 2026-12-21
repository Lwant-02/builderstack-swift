# builderstack for SwiftUI

builderstack's icons for SwiftUI on iOS 16 and macOS 13 and later. Each icon is drawn natively with `Canvas`, a press
plays its move and its own sound, and hover, if you turn it on, plays the move alone. Modifiers set the style, size,
colour, sound and hover for every icon inside a view.

This package holds the free icons (100, and every flag) in all ten styles, with the free motion feel (Snappy), and
each icon's own sound (there is one sound, with no theme or key to pick; PBI-030). The other icons and feels come with
a licence (PBI-015) and never ship here.

## Adding it

In Xcode, File › Add Package Dependencies, with the package's address; or in `Package.swift`:

```swift
.package(url: "https://github.com/Lwant-02/builderstack-swift", from: "1.0.0")
```

That address is a public mirror the release pushes each version to (PBI-017): this folder, with its generated icons
and sounds, tagged with the version.

## An icon

```swift
import builderstack

BuilderstackIcon(.bell)                                   // decorative: hidden from VoiceOver
BuilderstackIcon(.bell, label: "Notifications")           // read as an image with that name
BuilderstackIcon(.bell).iconVariant(.bold).iconSize(32)   // a style and a size of its own
```

An icon's name is its name in the library with a small first letter: `.bell`, `.arrowUpRight`, `.japan`.
`BuilderstackIcon.Name.all` lists them.

| Modifier | What it does |
| --- | --- |
| `.iconVariant(_:)` | The style: `.linear`, `.bold`, `.outline`, `.twotone`, `.duotone`, `.bulk`, `.broken`, `.glass`, `.bubbly` or `.sticker`. Without it, `.linear` |
| `.iconSize(_:)` | Width and height, in points. Without it, 24 |
| `.iconColor(_:)` | Its colour. Without it, the foreground style around it. Flags keep their own colours |
| `.iconSound()` | The sound, on. Without it, no sound, and no audio starts |
| `.iconHover(_:)` | Pointing at it plays the press move, with no sound. Off without it |

They're environment values, so one on a view sets every icon inside it, and one on an icon wins over it.

## A press

A tap or click on the icon plays it, inside a button too. To play it when something else happens, pass a value that
changes: `BuilderstackIcon(.bell, trigger: saved)` plays each time `saved` changes.

Sounds play as ambient audio: they mix with music, and the silent switch on an iPhone mutes them. Under Reduce motion
an icon doesn't move, and its sound still plays.

## How it's made

Nothing in `Sources/builderstack/Resources/` or `Sources/builderstack/Generated/` is written by hand, and git ignores
both. `pnpm bs swift` writes them from `icons/`, through `core/src/native.ts` and `tools/src/swift.ts`:

- `Resources/icons.json`: every free icon's drawing as outlines, its press move as keyframes, and each style's
  paint and effects, the same data the React package draws from.
- `Resources/Sounds/<id>.caf`: each icon's press sound, rendered by `core` from the kit at 24 kHz and stored as IMA4,
  or as μ-law where IMA4 can't follow a recording (under 18 dB signal to noise), about 12 KB each.
- `Generated/Icons.swift`: a name for each icon.

```bash
pnpm bs swift               # write the generated files
cd packages/swift && swift test       # the tests; BUILDERSTACK_SHEETS=<dir> also draws contact sheets to look at
swift run builderstack-lab            # a Mac window with every icon, to see and hear them
```

`pnpm test` and `pnpm build` run these where Swift and Xcode are, and skip with a message where they aren't. CI's macOS
job always runs them, builds for the iOS simulator, and keeps the contact sheets.

## Licence

The code is MIT. The icons and sounds are under the builderstack Free licence: use them in anything you make,
commercial or not; don't sell or republish them as icons or sounds of your own. The whole text is in
`LICENSE.md`, which ships with the package.
