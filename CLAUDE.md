# Winamp for macOS — a faithful reconstruction

A pixel-exact recreation of Winamp 2.9x as a native macOS application, written in Swift
with AppKit and AVFoundation. It loads real classic `.wsz` skin files.

**Read `PLAN.md` before doing any work.** It holds the phased build plan and the progress
checklist. At the start of a session: find the first unchecked step, do that. At the end of
a session: tick what you finished and note anything surprising in the "Field notes" section.

---

## Build and run

```bash
swift build                    # debug build
./Scripts/bundle.sh            # assemble Winamp.app from the built binary
open ./build/Winamp.app        # launch

./Scripts/run.sh               # all three of the above, one command
swift build -c release && ./Scripts/bundle.sh --release
```

There is **no Xcode on this machine** — only Command Line Tools (Swift 6.3.3, macOS 26 SDK).
That means no `xcodebuild`, no Interface Builder, no visual debugger, and no `.xcodeproj`.
Everything is SwiftPM plus shell scripts. Do not add a project file or a dependency that
requires Xcode to build.

The app bundle is assembled by hand in `Scripts/bundle.sh`: it copies the SwiftPM binary into
`Winamp.app/Contents/MacOS/`, writes `Info.plist`, copies `Resources/`, copies any SwiftPM
resource bundle (`Winamp_Winamp.bundle`), and ad-hoc signs with `codesign -s -`. Ad-hoc
signing is enough to run locally.

## Other commands

```bash
swift run WinampCheck                                # verification harness; non-zero on failure
swift run GenBaseSkin --out Resources/BaseSkin       # regenerate the default skin art
swift run SkinDump path/to/skin.wsz --out /tmp/dump  # decode a skin, write every sprite as PNG
swift Scripts/winbounds.swift                        # on-screen window geometry, from the window server
```

`SkinDump` is the main debugging tool for the skin pipeline. When a skin renders wrong, dump
its sprites to PNG and look at them before touching rendering code.

`WinampCheck` stands in for a test target — see the gotcha below on why there isn't one. Every
phase adds its checks to `Sources/WinampCheck/`.

`winbounds.swift` reads window geometry from the window server rather than from the app, which
is the only honest way to confirm a window really is 275×116 on screen.

---

## Architecture

```
Sources/
  WinampSkin/        library: zip reader, BMP decoder, sprite atlas, .txt config parsers.
                     No AppKit, so the command line tools can link it too.
  Winamp/            the application
    Audio/           AVAudioEngine graph, EQ, FFT tap, playlist model, metadata
    Views/           NSView subclasses that blit sprites; buttons, sliders, bitmap fonts
    Windows/         one NSWindow per Winamp window, plus the docking/snapping manager
    Vis/             spectrum analyzer and oscilloscope
    Library/         media library index and folder scanning
    Support/         geometry constants, menus, preferences, hotkeys
  GenBaseSkin/       tool: draws our original default skin art, emits BMP sheets
  SkinDump/          tool: decodes a skin and writes every sprite as a PNG
  WinampCheck/       verification harness, in place of a test target
Scripts/
  bundle.sh          assembles build/Winamp.app by hand
  run.sh             build + bundle + launch
  winbounds.swift    reports real on-screen window geometry
```

### The audio graph

```
AVAudioPlayerNode → AVAudioUnitEQ (10 bands) → mainMixerNode → outputNode
                                                     ↑
                                          installTap → vDSP FFT → Visualizer
```

- The ten EQ bands are `60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000` Hz —
  exactly Winamp's. `AVAudioUnitEQ` gives us all ten natively; do not hand-roll biquads.
- Preamp maps to `AVAudioUnitEQ.globalGain`.
- Volume maps to `mainMixerNode.outputVolume`, balance to `pan`.
- The FFT tap runs on a real-time audio thread. Never allocate, lock, or touch AppKit inside
  it. Write into a preallocated ring buffer; the visualizer reads it from a `CVDisplayLink`
  or timer on the main thread.

### The skin pipeline

```
.wsz file  →  ZipArchive  →  [filename: Data]
                                   ↓
                            BMPDecoder  →  CGImage per sheet
                                   ↓
                    SkinSprites atlas tables  →  cropped CGImage per sprite
                                   ↓
              region.txt / pledit.txt / viscolor.txt parsers
                                   ↓
                              Skin (immutable value)  →  all views redraw
```

A `.wsz` is a plain ZIP. Filenames inside are **case-inconsistent** across the skin archive —
match case-insensitively, always. Some skins nest everything one directory deep; flatten.
Any missing file falls back to the base skin's equivalent, per sprite sheet, not per skin.

---

## Non-negotiable rules

**Pixel fidelity.** Every sprite is blitted at integer coordinates with
`CGContext.interpolationQuality = .none` and `shouldAntialias = false`. No smoothing, no
subpixel positions, ever. Double-size mode is an integer 2× transform, never a resize.

**Layer-backed views with `layer?.magnificationFilter = .nearest`** if you use layers at all.
A blurry pixel is a bug of the same severity as a crash.

**Geometry is fixed.** Main window 275×116. Equalizer 275×116. Playlist 275×116 minimum,
growing in steps of 25px horizontally and 29px vertically. Windowshade heights: main 14px,
equalizer 14px, playlist 14px. These numbers are not suggestions.

**Coordinates are top-left origin.** Winamp's coordinate space, and every sprite table in
this repo, is y-down from the top-left. AppKit's default is y-up from bottom-left. Set
`isFlipped = true` on every sprite view so the two agree, and never mix conventions.

**No copyrighted art in this repository.** Winamp's original skin bitmaps belong to Nullsoft.
`Resources/BaseSkin/` contains only art generated by `GenBaseSkin` — our own pixels. Sprite
*coordinates* are interface facts needed for file-format compatibility and are fine. Skins the
user supplies live outside the repo, in `~/Library/Application Support/Winamp/Skins/`, and
are never committed. Do not add a `.wsz` to git.

**AppKit, not SwiftUI.** SwiftUI's layout system fights fixed-size borderless shaped windows.
Every window is an `NSWindow` subclass with `styleMask = .borderless`, `isOpaque = false`,
`backgroundColor = .clear`.

**Real windows.** Main, Equalizer, Playlist, and Library are each a separate `NSWindow` —
the same way Winamp used separate OS windows. Snapping is implemented by moving sibling
window frames together, not by parenting views.

---

## Gotchas discovered the hard way

- **There is no test target, on purpose.** XCTest ships only with Xcode, so `import XCTest`
  fails outright. The Command Line Tools do include `Testing.framework`, but it sits outside
  the SDK search path, and once wired up with `-F` and two `-rpath`s it links, runs, and then
  discovers zero tests. Both paths were tried and abandoned. Use `WinampCheck`.
- **Never turn off `wantsDefaultClipping`.** It looks free on a window this small. It is not:
  it makes every partial invalidation repaint the whole front panel, and the visualizer asks
  for a frame twenty times a second. Anything that redraws on a timer belongs in its own
  subview, and should compose a frame and blit it once rather than filling pixel by pixel.
- **Measure CPU with `top -l`, not `ps -o %cpu`.** The latter is a cumulative average since
  launch, so it reports startup cost as though it were steady state.
- **Measure windows only after they settle.** A window read immediately after `open` reports a
  scaled-down frame — a 275×116 window measures 271×114 mid-appearance. Take the reading a
  second time before believing it.
- **Old BMPs break `NSImage`.** Classic skins ship 24-bit BI_RGB, 8-bit indexed, 4-bit,
  BI_BITFIELDS, RLE8, and negative-height (top-down) variants. ImageIO refuses several of
  them. `BMPDecoder.swift` is a from-scratch decoder for exactly this reason — do not
  "simplify" it back to `NSImage(data:)`.
- **Magenta is not transparent.** Winamp skins have no alpha channel and no color key.
  Window shape comes from `region.txt` only. Do not key out any color.
- **`region.txt` is optional.** Most skins omit it; those windows are plain rectangles.
- **The playlist uses a real font, not a bitmap font.** `pledit.txt` names a system font.
  The *main window title* uses the `TEXT.bmp` bitmap font. Two different text systems.
- **`TEXT.bmp` is 155×18** — a 31×3 grid of 5×6 glyph cells. `NUMBERS.bmp` is 9×13 cells.
- **Time display digits.** In "remaining" mode the leading `-` reuses the middle pixel row of
  the `8` glyph in some skins; `NUMS_EX.bmp` (108×13) supplies a proper minus and replaces
  `NUMBERS.bmp` when present.
- **Sheets can be short.** A skin may ship a sheet smaller than spec. Clamp crops to the
  actual image bounds and fall back to base-skin sprites for anything out of range, rather
  than crashing or drawing garbage.

---

## Reference material

The classic skin format is documented at these URLs. Re-fetch them if you need detail beyond
what is in `Sources/Winamp/Skin/SkinSprites.swift`:

- `https://winampskins.neocities.org/` — archived official skinning tutorial, per window
- `https://www.alpha-ii.com/Info/Template.html` — sheet dimensions and cell sizes
- `http://justsolve.archiveteam.org/wiki/Winamp_Skin` — file-format overview
- `https://github.com/captbaritone/webamp` — MIT, browser reimplementation. Useful as a
  cross-check on sprite coordinates and behavior. **We do not vendor or copy its code**;
  this is an independent Swift implementation.

Verified sprite-sheet dimensions (minimum, in pixels):

| Sheet | Size | Sheet | Size |
|---|---|---|---|
| `MAIN` | 275×116 | `EQMAIN` | 275×315 |
| `TITLEBAR` | 344×86 | `EQ_EX` | 275×56 |
| `CBUTTONS` | 136×36 | `PLEDIT` | 280×186 |
| `SHUFREP` | 92×85 | `POSBAR` | 307×10 |
| `VOLUME` | 68×433 | `BALANCE` | 47×433 |
| `MONOSTER` | 56×24 | `PLAYPAUS` | 48×9 |
| `NUMBERS` | 99×13 | `NUMS_EX` | 108×13 |
| `TEXT` | 155×18 | `GEN` / `GENEX` | 178×86 / 112×59 |

---

## Conventions

- Swift 6 strict concurrency. UI is `@MainActor`. Audio callbacks are not — keep the boundary
  explicit and narrow.
- Deployment target is macOS 14. Keep `Package.swift` and `MIN_MACOS` in `Scripts/bundle.sh`
  in agreement.
- `Skin` is an immutable value type. Changing skins replaces it wholesale and triggers a full
  redraw; nothing mutates a loaded skin in place.
- Sprite names are an enum, not strings, so a typo is a compile error.
- Prefer plain `NSView` + `draw(_:)` over layers. This UI is small and redraws are cheap.
- No third-party dependencies. The zip reader uses the system `Compression` framework; the
  FFT uses `Accelerate`. If you think you need a package, you probably need 150 lines instead.
