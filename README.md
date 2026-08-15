# Winamp for macOS

A pixel-exact reconstruction of the classic Winamp 2.9x interface, written from scratch in
Swift with AppKit and AVFoundation. It loads real `.wsz` skin files — the same ones people
made between 1998 and 2005.

![The main window](docs/images/window.png)

Native, not a wrapper. No Electron, no web view, no third-party dependencies. A 2 MB app
bundle that opens instantly and sits at about 5% of a core with the spectrum analyzer running.

---

## Why

Winamp's interface is one of the few pieces of nineties software people still describe from
memory: the 275×116 window, the green LED clock, the sliding marquee, the three windows that
snapped together. This is an attempt to rebuild that exactly, on a Mac, as a real application.

The interesting constraint is the skin format. A `.wsz` is a ZIP of bitmaps and text files
whose layout is fixed by convention — sprite coordinates that thousands of artists drew
against. Getting those right is what makes a skin from 1999 come up looking the way its author
intended.

---

## The windows

| | |
|---|---|
| ![Equalizer](docs/images/window-eq.png) | **Equalizer** — ten bands at Winamp's own frequencies, preamp, presets, and a response curve drawn with the colours the skin supplies for it. |
| ![Playlist](docs/images/window-playlist.png) | **Playlist** — tiled and step-resizable, drag reordering, multi-select, sorting, `.m3u` and `.pls`. |
| ![Library](docs/images/window-library.png) | **Library** — folder scanning with tag reading, incremental rescans, type-ahead search. |

All screenshots are the default skin, which is original artwork generated in code. See
[Provenance](#provenance).

---

## Requirements

- macOS 14 or later
- Swift 6.0+ toolchain (Command Line Tools are enough — **Xcode is not required**)

## Build and run

```bash
git clone <this repo>
cd winamp
./Scripts/run.sh          # build, assemble Winamp.app, launch
```

Or step by step:

```bash
swift build                       # or: swift build -c release
./Scripts/bundle.sh               # assemble build/Winamp.app
open build/Winamp.app
```

There is no `.xcodeproj`. The app bundle is assembled by a shell script that writes the
`Info.plist`, copies resources, generates the icon, and ad-hoc signs the result — enough to run
locally without a developer account.

## Using it

Drop audio files or folders on the window to play them. Drop a `.wsz` on it to change skin.

| Key | | Key | |
|---|---|---|---|
| `z` `x` `c` `v` `b` | previous, play, pause, stop, next | `↑` `↓` | volume |
| `l` | open file | `←` `→` | seek ±5s |
| `j` | jump to playlist | `⌘A` | always on top |
| `r` / `s` | repeat / shuffle | `⌘D` | double size |
| `⌥E` / `⌥G` | playlist / equalizer | | |

Media keys work, and the current track appears in Control Centre. Right-click the title bar,
or click the `O` on the clutter bar, for skins and window options.

Skins live in `~/Library/Application Support/Winamp/Skins/`. There are tens of thousands
archived at [the Internet Archive](https://archive.org/details/winampskins) and the
[Winamp Skin Museum](https://skins.webamp.org).

---

## How it works

```
Sources/
  WinampSkin/     zip reader, BMP decoder, sprite atlas, .txt parsers (no AppKit)
  Winamp/         the app: Audio/ Views/ Windows/ Vis/ Library/ Support/
  GenBaseSkin/    draws the default skin and the app icon, emits BMPs
  SkinDump/       decodes a skin and writes every sprite as a PNG
  WinampCheck/    verification harness
```

**Audio.** `AVAudioPlayerNode → AVAudioUnitEQ (10 bands) → mixer → output`, with a tap feeding
a vDSP FFT for the visualizer. The ten bands are Winamp's own — 60 Hz through 16 kHz — and
`AVAudioUnitEQ` provides exactly ten, so there are no hand-rolled biquads. Gapless playback
queues the next file on the same node while the current one is still playing.

**Skins.** `.wsz` → ZIP reader (system `Compression` framework, raw DEFLATE) → BMP decoder →
sprite atlas → cropped `CGImage` per sprite, plus `region.txt`, `pledit.txt` and
`viscolor.txt`. Both the ZIP reader and the BMP decoder are written from scratch: `NSImage`
cannot open several of the bitmap variants 1998-era skins actually ship.

**Drawing.** Every sprite is blitted at integer coordinates with interpolation off and
antialiasing disabled. Double-size mode is an integer 2× transform, never a resize. Windows are
real `NSWindow`s — the same way Winamp used separate OS windows — and docking is implemented by
moving sibling frames together.

There are no third-party dependencies.

---

## Verification

There is no test target, on purpose: XCTest ships only with Xcode, and the Command Line Tools'
swift-testing builds but discovers nothing. Verification is executables that exit non-zero.

```bash
swift run WinampCheck                    # 1189 checks: atlas, decoders, parsers, base skin
swift run SkinDump --scan Skins          # load every skin in a folder, report what broke
./build/Winamp.app/Contents/MacOS/Winamp --selftest       # playlist, m3u, snapping geometry
./build/Winamp.app/Contents/MacOS/Winamp --audiotest f.wav
./build/Winamp.app/Contents/MacOS/Winamp --gaplesstest dir
./Scripts/shot.sh                        # render the windows offscreen to PNG
```

`--render` draws through the real view code rather than photographing the screen, so it needs
no Screen Recording permission and captures the view rather than whatever is on top.

The checks earned their keep. Among the bugs they caught:

- Two `playpaus.bmp` sprites were listed 9px wide at x=36 and x=39 — overlapping each other and
  running past the end of a sheet that **every** real skin ships at 42×9. They are 3px.
- The balance slider's film strip was indexed from the left edge. The format indexes it by
  *distance from centre*, so every real skin would have rendered wrong.
- Shuffle stranded tracks, probabilistically. Both `select` and `rebuildShuffleOrder` moved the
  shuffle cursor to wherever the current track had landed, which silently marks everything
  ahead of it as already played. Pick a track that shuffled late and the rest never plays.
- `installTap` takes an imported Objective-C block that is not `@Sendable`, so a closure written
  inside an `@MainActor` type inherits main-actor isolation and Swift 6 compiles in an executor
  assertion that traps the instant the audio thread calls it.

Against a corpus of twelve real skins from 1999–2005: **all load, none fail** — including one
archive with corrupt CRCs on four sheets, which Winamp itself renders and so does this.

---

## Not implemented

Listed plainly rather than left to be discovered:

| | |
|---|---|
| **Ogg Vorbis / Opus** | Core Audio has no decoder. MP3, AAC, ALAC, FLAC, WAV and AIFF all work. |
| **Crossfade** | Gapless works by queueing on one player node; crossfading needs two playing at once with opposing ramps. A rework of that design, not an addition. |
| **Custom cursors** | A skin's `.cur` files are extracted but never installed. |
| **`GEN`/`GENEX` sprites** | The one part of the atlas never verified against real skins. The library window is built on the playlist's chrome rather than on unverified coordinates. |
| **Library folder watching** | Rescans are manual, though already incremental. |
| **Preferences window** | Everything it would hold is on the options menu. |
| **Milkdrop / AVS, modern `.wal` skins** | Out of scope. Classic `.wsz` only. |

`PLAN.md` tracks all of this, with field notes on everything surprising that came up.

---

## Provenance

**This is an independent reimplementation.** It is not affiliated with, endorsed by, or derived
from Nullsoft, Radionomy, or Llama Group. "Winamp" is their trademark, used here only to
describe what this program reconstructs.

**No original Winamp assets are in this repository.** The default skin in `Resources/BaseSkin/`
is entirely original artwork, generated by `GenBaseSkin` from a palette file — every pixel
authored in code in this project. Run `swift run GenBaseSkin` to regenerate it.

**Sprite coordinates are interface facts.** The tables in `SkinSprites.swift` describe where
things sit inside a file format, which is what makes third-party skins load correctly. They
describe the format; they are not artwork.

**Third-party skins belong to their authors.** Skins you download stay in
`~/Library/Application Support/Winamp/Skins/` and are never committed — `.gitignore` blocks
`*.wsz` outright. Please respect the terms the artists released them under.

No code was copied from any other implementation. [Webamp](https://github.com/captbaritone/webamp)
(MIT) was consulted as a cross-check on sprite coordinates and behaviour, and deserves credit
for documenting the format so thoroughly; this is a separate Swift implementation.

## License

MIT — see [`LICENSE`](LICENSE). Covers this project's own code; does not extend to Nullsoft's
trademark or to any third-party skin files, which remain their authors' work.

---

## Documentation

- **`README.md`** — this file
- **`CLAUDE.md`** — architecture, conventions, build commands, and gotchas found the hard way
- **`PLAN.md`** — the phased build plan, progress checklist, and field notes
