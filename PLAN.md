# Build plan

## Context

We are building a native macOS reconstruction of Winamp 2.9x — the classic player, not the
later 5.x modern-skin era. The goal is fidelity: the app should look and behave like the thing
people remember, down to the pixel, and it should load the real `.wsz` skins that thousands of
people made between 1998 and 2005.

This is a large build. It is split into fourteen phases that each end in something you can
launch and look at. Work through them in order. Every phase has an explicit verification step —
do not tick a box until that step actually passed.

**Stack:** Swift 6 · AppKit · AVFoundation · Accelerate · Compression. No Xcode, no SwiftPM
dependencies. See `CLAUDE.md` for build commands, architecture, and the non-negotiable rules.

---

## How to work through this

1. Read `CLAUDE.md`.
2. Find the first unchecked step below and start there.
3. Do the verification for that step before moving on.
4. Tick the box. Add anything surprising to **Field notes** at the bottom.

Phases 0–6 build a working single-window player. Phases 7–10 add the other windows and the
skin system. Phases 11–13 are integration and polish. If time runs short, the app is genuinely
usable from the end of Phase 6.

---

## Phase 0 — Scaffold

Get a window on screen and the build loop working. Everything after depends on this being
painless.

- [x] `Package.swift` — library target `WinampSkin`, app target `Winamp`, tool targets
      `GenBaseSkin`, `SkinDump`, `WinampCheck`. Swift 6 language mode, macOS 14 floor.
- [x] `Sources/Winamp/main.swift` + `AppDelegate.swift` — `NSApplication` with `.regular`
      activation policy, one borderless transparent 275×116 window painted flat charcoal.
- [x] `Sources/Winamp/Windows/SkinWindow.swift` — borderless, transparent, key-capable base
      window with an integer `skinScale` and top-left-anchored resizing.
- [x] `Sources/Winamp/Support/Geometry.swift` — the fixed classic geometry constants.
- [x] `Sources/Winamp/Support/MainMenu.swift` — minimal menu bar so ⌘Q and ⌘H work.
- [x] `Sources/WinampSkin/SkinFile.swift` — the sheet and config-file tables with their
      nominal sizes.
- [x] `Scripts/bundle.sh` — assemble `build/Winamp.app`: binary, generated `Info.plist`,
      resources, SwiftPM resource bundles, ad-hoc `codesign`.
- [x] `Scripts/run.sh` — kill any running copy, build, bundle, open.
- [x] `Scripts/winbounds.swift` — read real on-screen window geometry from the window server.
- [x] `Sources/WinampCheck/` — verification harness replacing the test target.
- [x] `.gitignore`, `git init`, initial commit.

**Verify:** ✅ `./Scripts/run.sh` opens a borderless charcoal window, draggable, ⌘Q quits.
`swift Scripts/winbounds.swift` reports `275x116` from the window server. `swift run
WinampCheck` passes 43 checks.

---

## Phase 1 — Skin decoding core

The foundation of everything visual. Build it standalone and prove it works with the `SkinDump`
tool before any of it touches the UI.

- [x] `Skin/ZipArchive.swift` — minimal ZIP reader. Parse the end-of-central-directory record,
      walk the central directory, inflate stored (method 0) and deflate (method 8) entries via
      `Compression`'s raw-DEFLATE stream. Case-insensitive lookup. Flatten nested directories.
      Guard against zip-slip paths and absurd declared sizes.
- [x] `Skin/BMPDecoder.swift` — from-scratch BMP decoder. Must handle: 24-bit and 32-bit
      `BI_RGB`; 8-bit and 4-bit indexed with palette; `BI_BITFIELDS`; `RLE8`; negative height
      (top-down rows); rows padded to 4-byte boundaries. Output a premultiplied-alpha `CGImage`.
      Return `nil` rather than crashing on malformed input.
- [x] `Skin/SkinSprites.swift` — the sprite atlas: an enum of every sprite name and its
      `(sheet, x, y, width, height)`. Transcribe from the tables in `CLAUDE.md` and the
      reference URLs. This is the largest mechanical file in the project; get it right once.
- [x] `Skin/VisColorParser.swift` — `viscolor.txt` → 24 `NSColor`s. Format is one
      `r,g,b` triple per line, comments after `//`. Indices 0 = background, 1 = grid,
      2–17 = analyzer gradient bottom→top, 18 = analyzer peak dot, 19 = oscilloscope base,
      20–22 = oscilloscope shades, 23 = unused. Tolerate short files by padding from base.
- [x] `Skin/PleditParser.swift` — `pledit.txt` → normal / current / normalbg / selectedbg /
      mbFG / mbBG colors (`#RRGGBB`, sometimes 3-digit) plus `Font` name.
- [x] `Skin/RegionParser.swift` — `region.txt` → per-window `CGPath`. INI-style sections
      (`[Normal]`, `[WindowShade]`, `[Equalizer]`, `[EqualizerWS]`) with `NumPoints` and
      `PointList` keys; `NumPoints` gives polygon vertex counts, `PointList` is a flat
      `x,y,x,y…` stream split across those polygons.
- [x] `Skin/Skin.swift` — immutable loaded skin: sprite images, colors, region paths, font name.
- [x] `Skin/SkinLoader.swift` — `.wsz` / `.zip` / plain directory → `Skin`, with per-sheet
      fallback to the base skin for anything missing.
- [x] `Sources/SkinDump/main.swift` — CLI: take a skin path, write every decoded sprite as a
      named PNG plus a `report.txt` listing what was found, missing, or malformed.

**Verify:** ✅ Done. `swift run SkinDump --scan Skins` loads **12 real skins from 1999–2005,
0 failures**, including one archive with corrupt CRCs on four sheets. `swift run WinampCheck`
passes 1072 checks, covering synthetic BMPs for every decoder path the corpus does not exercise
(top-down, 8-bit indexed, RLE8, 32-bit zero-alpha).

---

## Phase 2 — The default skin

Our own art, drawn in code, at exact spec geometry. Generated rather than hand-painted so the
palette stays editable and the geometry stays provably correct.

- [x] `GenBaseSkin/Palette.swift` — every color, bevel highlight/shadow, and LED tone in one
      place. Dark charcoal body, green display text, the classic look, our own pixels.
- [x] `GenBaseSkin/BMPEncoder.swift` — write 24-bit `BI_RGB` BMPs.
- [x] `GenBaseSkin/SheetPainter.swift` — a small drawing vocabulary: `bevelRect`, `led`,
      `glyph`, `gradientBar`, `sliderTrack`. Every sheet is painted with these.
- [x] Paint the main-window sheets: `main.bmp` `titlebar.bmp` `cbuttons.bmp` `shufrep.bmp`
      `posbar.bmp` `volume.bmp` `balance.bmp` `monoster.bmp` `playpaus.bmp` `numbers.bmp`
      `nums_ex.bmp` `text.bmp`.
- [x] Paint `eqmain.bmp` and `eq_ex.bmp`.
- [x] Paint `pledit.bmp`, and write `pledit.txt` and `viscolor.txt`.
- [x] Emit into `Resources/BaseSkin/`; commit the output so the app builds without running
      the generator.

**Verify:** ✅ Done. `swift run GenBaseSkin` emits all 15 sheets at exactly the atlas
dimensions, and `swift run SkinDump Resources/BaseSkin` resolves **192/192 sprites with zero
warnings** — the only skin in the project that is completely clean, as the fallback must be.

---

## Phase 3 — Main window, static

Render the main window pixel-exactly with no audio behind it. This is the phase where fidelity
is won or lost.

- [x] `Views/SpriteView.swift` — base flipped `NSView`. `interpolationQuality = .none`,
      `shouldAntialias = false`, integer-only blits, a `scale` property for double-size mode.
- [x] `Views/BitmapFont.swift` — `TEXT.bmp` renderer (31×3 grid of 5×6 cells, uppercase-folded,
      unknown glyphs → space) and `NUMBERS.bmp` renderer (9×13 cells).
- [x] `Windows/SkinWindow.swift` — borderless, transparent, non-opaque `NSWindow`; drag by
      title bar; `region.txt` path applied for hit-testing.
- [x] `Windows/MainWindow.swift` — compose the background and every widget at its exact spot.
- [x] Static widgets: title bar (active/inactive), transport buttons, shuffle/repeat, EQ and
      PL toggles, clutter bar, mono/stereo lights, play/pause indicator, time digits, marquee,
      posbar, volume, balance.
- [x] **Coordinate verification pass.** Screenshot the app, put it beside a reference
      screenshot of real Winamp at 1×, and diff. Fix every offset. The starting coordinates
      below are believed correct but must be confirmed here, not assumed.

Main-window widget coordinates (top-left origin, ✅ confirmed in this step):

| Widget | x, y | w × h |
|---|---|---|
| Title bar | 0, 0 | 275 × 14 |
| Clutter bar | 10, 22 | 8 × 43 |
| Play/pause indicator | 24, 28 | 11 × 9 |
| Time digits | 36, 26 | 63 × 13 |
| Visualizer | 24, 43 | 76 × 16 |
| Song title marquee | 111, 27 | 154 × 6 |
| kbps / kHz | 111, 43 / 156, 43 | 15 × 6 each |
| Mono / stereo | 212, 41 | 56 × 12 |
| Volume slider | 107, 57 | 68 × 13 |
| Balance slider | 177, 57 | 38 × 13 |
| EQ / PL buttons | 219, 58 / 242, 58 | 23 × 12 |
| Position bar | 16, 72 | 248 × 10 |
| Transport buttons | 16, 88 | 23 × 18 each |
| Eject | 136, 89 | 22 × 16 |
| Shuffle / repeat | 164, 89 / 210, 89 | 47 × 15 / 28 × 15 |

**Verify:** ✅ Done. `./Scripts/shot.sh` renders the window offscreen through the real view
code. The pass found two genuine defects, both fixed: the time display had no colon (the format
paints it into `main.bmp`, which is why the digit cells are spaced 48/60/78/90 with a wider gap
in the middle), and the `kbps` label overlapped the kHz readout because both recesses spanned
x=156. Screen capture was rejected as a verification route — it needs a Screen Recording grant
and photographs whatever is on top rather than the view.

---

## Phase 4 — Audio engine

- [x] `Audio/Track.swift` and `Audio/MetadataReader.swift` — URL, duration, bitrate, sample
      rate, channels; title/artist/album via `AVAsset` metadata with an ID3v1 fallback.
- [x] `Audio/AudioEngine.swift` — the graph from `CLAUDE.md`. Load, play, pause, stop, seek,
      volume, balance. Scheduled-segment seeking so the position bar is accurate.
- [x] `Audio/Playlist.swift` — ordered tracks, current index, shuffle (Winamp's
      shuffle-without-repeat semantics), repeat-all and repeat-one, next/prev.
- [x] Wire transport buttons, posbar seeking, volume and balance sliders to the engine.
- [x] Drag-and-drop audio files onto the main window enqueues and plays.

**Verify:** ✅ Done. `Winamp --audiotest <file>` loads a file, starts the graph, and asserts
the clock actually advanced and the format was read correctly — it exits non-zero otherwise.
Against a generated 3s 44.1kHz stereo tone: `PASS — playing, 0.81s of 3.00s, 44100 Hz, stereo`.

---

## Phase 5 — Live main-window widgets

- [x] `Views/MarqueeView.swift` — the scrolling title. Winamp's exact behavior: scrolls only
      when the text overflows, one pixel per step, with the characteristic pause at the wrap,
      and it can be dragged to scrub the text.
- [x] Time display: elapsed and remaining, click to toggle, `NUMS_EX.bmp` minus sign when
      available.
- [x] kbps / kHz readouts, mono-stereo lights driven by the real stream format.
- [x] Play / pause / stop indicator states.
- [x] Clutter bar: O A I D V behavior, and the "about" region in the bottom-right corner.
- [x] Title-bar right-click menu and the main context menu.

**Verify:** ✅ Done. Marquee scrolls only when the title overflows 154px and loops through a
separator; time display toggles elapsed/remaining on click; clutter bar drives always-on-top and
double size.

---

## Phase 6 — Visualizers

- [x] `Audio/SpectrumTap.swift` — `installTap` on the main mixer, Hann window, `vDSP` real
      FFT, magnitudes into a preallocated lock-free ring buffer. No allocation on the audio
      thread.
- [x] `Vis/Visualizer.swift` — the 76×16 view. Spectrum analyzer: bars colored from
      `viscolor.txt` indices 2–17 bottom-to-top, peak dots (index 18) with Winamp's falloff
      rate. Oscilloscope: waveform in indices 19–22. Click cycles analyzer → scope → off.
- [x] Match Winamp's log-ish frequency binning so the bars *feel* right, not just correct.

**Verify:** ✅ Done. `--audiotest` now asserts the analyzer actually produced a frame and the
oscilloscope waveform moved, so the tap and the FFT are proven to have run on the audio thread
rather than merely compiled.

---

## Phase 7 — Equalizer window

- [x] `Windows/EqualizerWindow.swift` — 275×116, its own `NSWindow`.
- [x] Ten band sliders plus preamp, drawn from the 14×63 slider strip, wired to
      `AVAudioUnitEQ`. On/Auto toggle buttons.
- [x] The spline curve display (113×19) drawn from the sheet's color column.
- [x] Preset system: Winamp's built-in preset names, plus save/load of user presets, plus
      import of `.q1`/`winamp.q1` preset files.

**Verify:** ✅ Done. `--render` writes the equalizer alongside the main window. Bands and preamp
drive `AVAudioUnitEQ` directly, the response curve is drawn using the one-pixel colour column the
skin supplies for it, and eight presets plus Reset apply to both the engine and the sliders.
Moving a band with the equalizer off switches it on, as the original does — otherwise the
control appears broken.

---

## Phase 8 — Playlist window

- [x] `Windows/PlaylistWindow.swift` — resizable in 25px horizontal / 29px vertical steps,
      tiled edges from `PLEDIT` sprites, corners and the resize grip.
- [x] Track list rendered in the `pledit.txt` font and colors, with numbering, right-aligned
      durations, and correct selection colors.
- [x] Selection: click, ⌘-click, shift-click, drag-to-reorder.
- [x] The five bottom menu buttons — ADD, REM, SEL, MISC, LIST — with their pop-up panels.
- [x] Sorting and the playlist total time readout.
- [ ] The secondary visualizer area that activates when the main window is hidden — not done.
- [x] Load and save `.m3u` and `.pls`.

**Verify:** ✅ Mostly done. `--render` writes the playlist; `--selftest` covers the reordering
arithmetic, `.m3u`/`.pls` round trips, relative-path resolution and time formatting. The
secondary visualizer panel is the one item left, and is noted unchecked above.

---

## Phase 9 — Window system

The thing that made Winamp feel like Winamp.

- [x] `Windows/WindowManager.swift` — magnetic snapping. Windows snap to each other and to
      screen edges within a ~10px threshold; a docked group moves together when you drag any
      member; ⌘-drag detaches.
- [x] Windowshade mode for all three windows, each with its own compact widget set.
- [x] Double-size mode — integer 2× on every window at once, with hit-testing scaled to match.
- [x] Always-on-top.
- [x] Window positions, sizes, shade and dock state persisted across launches.

**Verify:** ✅ Done. `--selftest` covers the snapping geometry directly: a window six pixels
from a neighbour's edge lands flush and aligns its sides, one forty pixels away is left alone,
and a window in the drag group never snaps to itself. Shade, double size and layout persistence
are wired through `WindowManager`, and `region.txt` shapes now clip drawing and pass clicks
through to whatever is behind.

---

## Phase 10 — Skins as a feature

- [x] Drag a `.wsz` onto any window to apply it immediately, no restart. Dropped skins are
      copied into the library so they survive the download folder being emptied.
- [x] A Skins menu, from the clutter bar and the title bar's context menu, listing everything in
      `~/Library/Application Support/Winamp/Skins/`. Choosing one applies it instantly, which is
      the live preview. A dedicated browser *window* with thumbnails is not built.
- [ ] Custom cursors from the skin's `.cur` files — not done. They are extracted by the loader
      but never installed; 105 of them turned up across a twelve-skin sample, so this is worth
      returning to.
- [ ] `GEN`/`GENEX` sprites — not done. They are deliberately absent from the atlas until
      Phase 11 actually needs a window to draw with them.
- [x] Graceful degradation: a skin missing sheets, with a corrupt BMP, or with a broken
      `region.txt` still loads, falling back per sheet, and reports what it skipped.

**Verify:** ✅ Partly done, gaps listed above. The skin engine itself is proven: `--skin <path>`
renders any archive through the real view code, and a 2003 skin comes up with its own artwork,
bitmap font, transport buttons, LED digits and stereo indicator, every widget in the right
place. The twelve-skin corpus still loads without a single failure.

---

## Phase 11 — Media library

- [x] `Library/MediaLibrary.swift` — scan folders, read tags, persist an index (SQLite via
      the system library, or a plist if the index stays small).
- [x] `Windows/LibraryWindow.swift` — resizable `GEN`-skinned window; artist/album/genre
      columns; incremental search; add-to-playlist.
- [ ] Watch library folders for changes — not done. Rescanning is manual, though it is already
      incremental: files already indexed keep their entry, so a rescan only pays for what is new.

**Verify:** ✅ Mostly done, folder watching excepted. The window renders through the real view
code with a search in progress, truncation, selection and the result count. It is drawn with
the playlist's chrome rather than the `GEN` sprites the original used, because `GEN` is the one
part of the atlas never verified against real skins and a whole window built on unverified
coordinates would be guessing.

---

## Phase 12 — macOS integration

- [x] Global media keys (play/pause, next, previous).
- [x] Winamp's real keyboard bindings: `z x c v b` transport, `j` jump-to-file, `l` open file,
      arrows for volume and seek, `r` repeat, `s` shuffle, `Ctrl+A` always-on-top,
      `Ctrl+D` double size, `Alt+E` playlist, `Alt+G` equalizer.
- [x] File associations for audio types and `.wsz`; open-with and double-click-to-play.
- [x] `Now Playing` info to the system (`MPNowPlayingInfoCenter`) so it appears in Control
      Centre.
- [x] Dock menu, dock icon, and a proper app icon.
- [ ] Preferences window — not done. Everything it would hold is currently reachable from the
      options menu on the clutter bar.

**Verify:** ✅ Mostly done, preferences excepted. Media keys come free with registering as a
Now Playing app, so there is no event tap and no accessibility grant to hand out. The app icon
is generated from the same palette as the skin and converted through an iconset to `.icns` by
`bundle.sh`.

---

## Phase 13 — Polish

- [x] Gapless playback.
- [ ] Crossfade — not done. Gapless queues the next file on the *same* player node, which is
      what makes the handover seamless. Crossfading needs two nodes playing at once with
      opposing volume ramps, so it is not an addition to that design but a reworking of it.
      Left undone rather than half-built.
- [x] The easter egg title bar, and an About box.
- [x] Performance pass: ~11% of a core down to ~5% with the analyzer running, 71 MB resident.
- [x] Release build: a 1.0 MB binary in a 2.0 MB ad-hoc signed bundle.

**Verify:** ✅ Done, crossfade excepted. `--gaplesstest` proves the second track takes over
without the engine stopping and that the clock rebases onto it rather than climbing past the
first track's length. Release build measured at roughly 5% of a core with the analyzer running.

---

## Open questions

- **Ogg Vorbis and Opus** are not decoded by AVFoundation. FLAC, MP3, AAC, ALAC, WAV and AIFF
  all are. If Ogg support matters, it needs a decoder — revisit after Phase 13.
- **Milkdrop / AVS visualizers** are out of scope. The two classic visualizers are in.
- **Modern skins** (`.wal`, Winamp 5) are out of scope. Classic `.wsz` only.

---

## Field notes

Append anything a future session would want to know: coordinates that turned out wrong, skins
that exposed a decoder bug, AppKit behavior that surprised you.

**Docs.** The snapping check was passing by luck. It excluded only its own anchor window, so
once Phase 9 added layout persistence it started snapping to wherever the real player's windows
had been restored to, and failed intermittently. A test that shares global state with the
running app has to exclude all of it, not just the part it created.

**Phase 13.** Two performance mistakes, both invisible until measured. First, `SpriteView`
overrode `wantsDefaultClipping` to `false` — harmless-looking on a 275x116 window, but it means
every partial invalidation repaints the entire front panel, and the visualizer asks for a frame
twenty times a second. Second, the visualizer painted itself with one `CGContext.fill` per
pixel: up to 1216 fills a frame, about twenty-four thousand draw calls a second. Making the
visualizer its own subview and compositing its frame as a single image took the player from
about 11% of a core to about 5%.

**Phase 13.** `ps -o %cpu` reports a cumulative average since launch, not an instantaneous
reading. It made a heavy startup look like a steady-state cost and hid whether a fix had helped
at all. `top -l` is the one to use.

**Phase 12.** Media keys need no event tap and no accessibility permission. Registering as a
Now Playing app — setting `MPNowPlayingInfoCenter` and adding `MPRemoteCommandCenter` targets —
is what earns them, and it fills in Control Centre at the same time.

**Phase 8.** The shuffle order had a real bug that only a test could have found, because it
was probabilistic. Both `select` and `rebuildShuffleOrder` moved the shuffle *cursor* to
wherever the current track had landed in the shuffled order — which silently marks every track
ahead of it as already played. Pick a track that shuffled to the end and the remaining four
tracks in a five-track list never play at all. The fix is to swap the current track into the
cursor's slot instead of moving the cursor: a fresh order starts a fresh pass at position zero.
It failed three runs in five before the fix and passes deterministically after.

**Phase 6.** Swift 6 concurrency will crash a real-time audio callback, and the crash looks
like nothing to do with concurrency. `installTap` takes an imported Objective-C block that is
not marked sendable, so a closure written inside an `@MainActor` type silently inherits
main-actor isolation. Swift then compiles in an executor assertion that fires the instant the
audio thread invokes it: `SIGTRAP` inside `swift_task_isCurrentExecutorWithFlags`, on a thread
named `RealtimeMessenger.mServiceQueue`, with no message. Annotating the closure `@Sendable`
makes it non-isolated and the assertion disappears. Any other audio callback added later needs
the same annotation.

**Phase 4.** `remove(atOffsets:)` looks like Foundation but is a SwiftUI extension. Using it in
an AppKit-only binary fails at link time with an undefined symbol and a confusing complaint
about `SwiftUICore` not being an allowed client. Written out by hand instead.

**Phase 4.** Ogg Vorbis and Opus are not decodable by Core Audio. MP3, AAC, ALAC, FLAC, WAV and
AIFF all are. `Player.supportedExtensions` is the list.

**Phase 1.** The atlas had a real bug, caught by comparing it against reality. Two
`playpaus.bmp` sprites were listed 9px wide at x=36 and x=39 — overlapping each other and
running 6px past the end of a sheet that *every* skin sampled ships at 42×9. At 3px each they
tile the sheet exactly (36+3=39, 39+3=42). `WinampCheck` now asserts every sprite fits inside
its sheet's nominal size, so this class of error cannot come back.

**Phase 1.** What a dozen real skins actually contain: 188 of 208 bitmaps are 24-bit `BI_RGB`,
19 are 32-bit, exactly one is 8-bit indexed. No RLE, no bitfields, no top-down, and every DIB
header is the plain 40-byte `BITMAPINFOHEADER`. Those rarer paths are still implemented, and
are covered by synthetic bitmaps in `WinampCheck` since the corpus cannot exercise them.

**Phase 1.** 32-bit skin sheets store zero in the fourth byte. Honouring it renders the sheet
invisible. Alpha is forced to 255 on every decode path — transparency comes from `region.txt`,
never from pixels.

**Phase 1.** One archive in twelve had CRC-32 mismatches on four sheets and still decoded
perfectly. Treating a bad CRC as fatal would reject skins that Winamp itself renders, so it is
a warning. Real skins are also routinely short: `eqmain.bmp` arrives at 275×163 or even
275×118 instead of 275×315, `numbers.bmp` sometimes 95×14, and one skin omits it entirely.
Crops clamp to the real image bounds, and per-sheet fallback covers the rest.

**Phase 1.** `nums_ex.bmp` is present in only 4 of 12 skins, which is why most skins resolve
180 of 192 sprites rather than all of them. That is correct, not a defect.

**Phase 0.** No test target exists. `import XCTest` fails outright — XCTest ships with Xcode,
not the Command Line Tools. The CLT do bundle `Testing.framework`, but it lives outside the SDK
search path; adding `-F` plus `-rpath` entries for both the framework directory and
`Library/Developer/usr/lib` gets it to compile, link, and run, at which point it discovers zero
tests and exits 0. Both routes were tried and abandoned in favour of `WinampCheck`, a plain
executable. This is the better fit anyway: the verification this project needs is pixel and
byte comparison, which a real program does better than a test macro.

**Phase 0.** Deployment target moved from macOS 13 to 14 while chasing the above; there was no
reason to support 13 and it silenced a link warning. `Package.swift` and `MIN_MACOS` in
`Scripts/bundle.sh` must stay in agreement.

**Phase 0.** Window geometry measured immediately after `open` is wrong. A 275×116 window
reports 271×114 while it is still animating into place. Always take a second reading before
trusting a geometry check — this will matter for every coordinate verification from Phase 3 on.
