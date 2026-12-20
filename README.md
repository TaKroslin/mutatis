# MUTATIS

**Change, as it should be.**

A thoughtfully small, native macOS file converter — local-first, quick to summon, and built around the workflows you actually repeat. Drag a file, shake the mouse, pick a glass bead, let go. No uploads, no accounts, no browser tabs.

<p>
  <img alt="macOS 27+" src="https://img.shields.io/badge/macOS-27%2B-111111?logo=apple&logoColor=white">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2F6B4E">
  <img alt="Version v1.3.0" src="https://img.shields.io/badge/release-v1.3.0-0E3B2E">
</p>

[English](README.md) · [简体中文](README.zh-CN.md) · [Screenshots](#screenshots) · [Installation](#installation) · [Releases](https://github.com/TaKroslin/mutatis/releases)

---

## Introduction

MUTATIS is a native macOS application for converting files between common image, document, audio and video formats. It began as a reaction to a small but constant annoyance: needing to change one file's format and having to open a browser, find a converter site, upload something private, wait behind a queue, and then download it again. The alternative — desktop converters with upsells and cluttered toolbars — rarely felt much better.

MUTATIS takes a different route. It is a Swift/SwiftUI + AppKit app with a deliberately small surface:

- **Local by default.** Conversions run on your Mac. MUTATIS contains no networking code, no telemetry, no accounts and no upload path. Some less common formats use optional command-line engines you install yourself (see [Technology stack](#technology-stack)); those also run locally.
- **A file queue that behaves like macOS.** Add files from Finder, set a target per file (or apply one target to a selection), reorder, undo, run, inspect metadata, Quick Look, reveal results. Nothing is overwritten: name collisions get a numbered suffix.
- **A quick trigger that is more than a menu.** While you are dragging files, shake the mouse (or press the global shortcut) and a ring of floating Liquid Glass beads appears under the pointer. Categories come first; choose one and that ring contracts while the next level of beads springs open. It is designed for a single gesture and a single decision.
- **A few things beyond format conversion.** Rotate, resize, compress, shrink under a size limit, strip metadata and vertically stack images; split or rotate PDFs; copy files to the clipboard; park files on a floating Shelf before dragging them out together. All of it stays on-device.

The interface strings are currently Simplified Chinese. The app was formerly known as Conv; v1.3 is its first public release under the MUTATIS name and new mark.

## Screenshots & animation

All visuals below were captured from the actual running MUTATIS 1.3.0 build on macOS 27 (dark appearance), using synthetic sample files. The ring and Shelf are shown over a plain matte-green backdrop for clarity; no desktop content or personal files are included.

### Shake ring — live loop

![Shake ring animation: the category ring contracts, format beads spring out, JPEG is highlighted, then returning to the Hub bounces the categories back](docs/screenshots/radial-demo.gif)

*30 fps GIF captured from the running app (800×829, ~5 s, loops). The first level (图片 / 文档 / 编辑 / 复制 / 暂存架) contracts; the target beads for 图片 spring out and bounce; JPEG is hovered; moving back to the centre Hub brings the category ring back with the same Q-bounce. The cursor mirrors the app's demo pointer path.*

| Main window | Conversion result |
|---|---|
| ![Mutatis main window](docs/screenshots/main-window.png) | ![Two files converted to PDF](docs/screenshots/conversion-result.png) |

![Shelf with collected files](docs/screenshots/shelf.png)

*Shelf: collect files from different places, drag out a selected group, share or copy them.*

See [docs/screenshots/README.md](docs/screenshots/README.md) for capture notes.

## Features

### Conversion
- Image formats: HEIC, JPEG, PNG, TIFF, BMP, GIF, AVIF, JPEG 2000; with ImageMagick also WebP, JPEG XL, ICO and PSD as outputs. Multi-image → one PDF; image or PDF → TXT via Apple Vision OCR.
- PDF: PNG / JPEG / TIFF per page at 72 / 150 / 300 DPI, TXT from the text layer, OCR to TXT, merge multiple PDFs into one.
- Text: Markdown, plain text, HTML and RTF → PDF with a custom CoreText renderer and paginated Markdown layout.
- Office: DOCX, DOC, XLSX, XLS, PPTX, PPT, ODT, ODS → PDF via a locally installed LibreOffice (`soffice --headless`).
- Audio: M4A, MP3, WAV, AAC, FLAC, OGG, Opus, AIFF. M4A uses AVFoundation; the others use ffmpeg when installed.
- Video: MP4, MOV, MKV, WebM, AVI, M4V, TS. AVFoundation exports MP4 / MOV / M4V and extracts an audio track to M4A; FFmpeg covers MP3 / WAV / AAC / FLAC / OGG / Opus / AIFF and the containers AVFoundation does not write (MKV, WebM, AVI, TS).
- Mixed batches are grouped by source kind and routed independently to a common target.
- Per-file targets: the bottom picker can be applied to the current selection or to all files; the row context menu sets one file directly.
- Headless CLI built into the same binary: `Mutatis --convert <file...> --to <ext> [--out <dir>]`, `--targets`, `--list`, `--version`, `--help`.

### Shake ring — one level at a time
- Drag one or more files and **shake the mouse**, or press the **global shortcut** (default `⌥⇧Space`; you can record your own in Settings).
- A ring of floating **Liquid Glass beads** appears at the pointer around a rounded-square Hub showing the file icon. The first level contains categories: image, document, audio, video, ebook (when applicable), **Edit**, **Copy** and **Shelf**.
- Hovering a category **contracts that ring** toward the Hub and then springs the next level of target beads out from the centre with an under-damped spring (`spring(response: 0.48, dampingFraction: 0.55)` after a short delay). Hovering a single bead makes it bounce slightly (1.08×, `spring(0.28, 0.55)`), flips it to ink green and gives a haptic tick.
- Releasing over a target runs it. Returning the pointer to the centre Hub brings the category ring back (Q-bounce) so a different category can be chosen.
- **Copy** and **Shelf** are direct categories on the first level — release over them and the action runs without a second level.
- **Safe triangle:** while travelling diagonally from a category towards the outer targets, a fan-shaped safe region (anchor → the full target arc of the active category) keeps the current category latched even if the pointer crosses another category's angular sector. When the pointer points where the active category has no target, the category switches; returning to the centre resets to the category level. A ~4 pt angular hysteresis prevents flicker on target boundaries.
- The bottom tips box was deliberately removed in 1.3: the ring is clear enough on its own. While working, only the Hub changes to a progress indicator.
- Settings → Shake ring: enable/disable, shake sensitivity (1–10), optional modifier that must be held, enable/disable the global shortcut, and record a new shortcut.

### Edit actions (always save a new file)
- **Rotate 90°** — images and every page of a PDF.
- **Resize** — image long edge down to a configured target; never upscales.
- **Compress** — lossy re-encode at the chosen quality; the output is kept only if it is smaller than the original.
- **Shrink under …** — iteratively finds a quality that fits under a size target, scaling down further if needed; lossless inputs are written as JPEG for this action.
- **Strip metadata** — removes EXIF / GPS / camera information while keeping orientation.
- **Stack vertically** — multiple images into one tall image in queue order.
- **Split PDF** — one PDF per page.
- Editable image formats: PNG, JPEG, TIFF, HEIC, BMP, GIF, AVIF, JPEG 2000; lossy ones are JPEG, HEIC, AVIF and JPEG 2000. Other files are skipped or reported with a Chinese explanation.
- Sizes and quality live in Settings → Edit actions: quality presets (0.80 / 0.65 / 0.45), target long edge (1080–3840 px) and size target (500 KB–5 MB).

### Copy and Shelf
- **Copy** puts the selected files on the system pasteboard as file URLs.
- **Shelf** is a floating glass panel that collects file references (it never moves or copies originals). New files go to the top and duplicates are de-duplicated.
- Click to select, `⌘`-click to toggle, `⇧`-click for a range, `⌘A` select all, `Delete` remove, `Esc` close (the shelf keeps its contents).
- Drag a selected row to drag the whole selected group out in shelf order; the hand icon in the header drags everything. Double-click opens; the context menu can open, reveal in Finder, copy paths or remove.
- Footer actions: Share… (system share picker), Copy all, Clear.
- Open it from the ring's Shelf bead, from the menu-bar item, or press the global shortcut when you are **not** dragging files.

### Queue and window
- Single native macOS window with a toolbar (`+`, `−`, Inspector, Settings), an empty state with drag-and-drop, and a native inset `List`.
- Multi-select, drag to reorder, Delete to remove, `⌘Z` undo up to 20 queue operations, `⇧⌘K` clear with confirmation.
- Output location: alongside source (default), a fixed folder, or ask each time. Existing files are never overwritten: `name 2.ext` is generated instead.
- Remembered preferences: target format, image quality, PDF DPI, OCR languages, output strategy and folder, maximum image edge.
- Inspector shows actual metadata (image dimensions / DPI / colour model; PDF pages and page size; video duration / dimensions / frame rate / codecs; audio sample rate / channels / bit rate) — unavailable values are omitted.
- Quick Look (`Space`) on the selection or the inspected item; `⌘↩` or `⌘R` starts / repeats conversion.
- Menu-bar extra: open/toggle Shelf, open the main window, Settings, Quit. Closing the main window leaves MUTATIS running in the menu bar.

### Notifications and system integration
- Completion, edit completion, failure and copy confirmations use **macOS system notifications** (`UserNotifications`): banners can be swiped away or cleared in Notification Center. Clicking a completion notification reveals the generated files in Finder. Banners are also presented while MUTATIS is frontmost. First launch asks for notification permission.
- No Dock-only hiding: MUTATIS has a normal Dock icon and also a menu-bar extra.
- UI strings: Simplified Chinese only at this time (no `.lproj` localization yet); code and technical metadata use Latin format names.

## Supported formats

The table reflects `CapabilityMatrix` in [`Format.swift`](Sources/MutatisCore/Format.swift). “Same format” targets are excluded for a single input file. Optional engines appear only when detected locally.

| Input | Outputs | Engine |
|---|---|---|
| Images: HEIC, JPEG, PNG, TIFF, BMP, GIF, AVIF, JPEG 2000 | The same native image set, PDF, TXT (OCR) | ImageIO, PDF context, Vision |
| Images: WebP, JPEG XL, ICO, PSD | Native image outputs, PDF, TXT (OCR); WebP / JPEG XL / ICO / PSD outputs when ImageMagick is installed | ImageIO read; ImageMagick optional |
| PDF | PNG, JPEG, TIFF (one per page), TXT (text layer), TXT (OCR); merging when more than one PDF is given | PDFKit, CoreGraphics, Vision |
| Text: Markdown, TXT, HTML, RTF | PDF | CoreText (custom Markdown renderer for `.md`) |
| Office: DOCX, DOC, XLSX, XLS, PPTX, PPT, ODT, ODS | PDF | LibreOffice `soffice --headless` (optional) |
| Ebooks: EPUB, MOBI, AZW3 | Another ebook format (EPUB / MOBI / AZW3) | calibre `ebook-convert` (optional) |
| Audio: M4A, MP3, WAV, AAC, FLAC, OGG, Opus, AIFF | M4A via AVFoundation; MP3 / WAV / AAC / FLAC / OGG / Opus / AIFF via ffmpeg | AVFoundation; ffmpeg optional |
| Video: MP4, MOV, M4V | MP4 / MOV / M4V; **M4A** (audio extraction) | AVFoundation |
| Video: MP4, MOV, MKV, WebM, AVI, M4V, TS | MP4 / MOV / M4V; M4A (audio extraction); MKV / WebM / AVI / TS and other audio targets with ffmpeg | AVFoundation; ffmpeg optional |

Not supported by design: PDF → Office, audio → video, directory recursion, cloud upload.

## Technology stack

- **Language / toolchain:** Swift 6.0 package (`swift-tools-version: 6.0`), language mode v5 for targets; SwiftPM; target `macOS("27.0")`; macOS 27 SDK.
- **UI:** SwiftUI (`Window`, `Settings`, `List`, `Form`, `Canvas`, `GlassEffectContainer`, `glassEffect(...)`, `GlassButtonStyle`), AppKit (`NSApplicationDelegate`, `NSPanel`, `NSStatusItem`, `NSEvent`, `NSPasteboard`, `NSWorkspace`, `NSSharingServicePicker`, `NSGlassEffectView` / `NSGlassEffectContainerView` in the drop overlay).
- **Apple frameworks:** Foundation, CoreGraphics, ImageIO, PDFKit, CoreText, Vision (`VNRecognizeTextRequest`), AVFoundation (`AVAssetExportSession`), UniformTypeIdentifiers, UserNotifications, Carbon.HIToolbox (global hotkey registration), Quartz (Quick Look), Combine.
- **Optional local command-line engines** (never bundled or downloaded; invoked as subprocesses when installed in `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin` or `/bin`): FFmpeg, LibreOffice, ImageMagick, calibre. `pandoc` is used only by the smoke-test script to create a sample EPUB if present.
- **Build tooling:** `scripts/build.sh` (release build, app bundle, icon via Xcode's `ictool` from Icon Composer, ad-hoc signing), `scripts/make-dmg.sh` (DMG, ZIP, SHA-256 checksums), `scripts/smoke.sh` (headless real-conversion smoke test using the app binary's CLI mode).
- **Dependencies:** none via SwiftPM (`Package.swift` declares no package dependencies), no `Package.resolved`, no vendored third-party source. The SHAKE-ring interaction and parts of the Shelf and Edit engine are adapted from SATF (MIT) — see [Third-party acknowledgements](#third-party-acknowledgements).

## Installation

### Prebuilt release

Download the latest release from [GitHub Releases](https://github.com/TaKroslin/mutatis/releases):

- `MUTATIS-1.3.0-macOS.dmg` — open it and drag **Mutatis** to Applications.
- `MUTATIS-1.3.0-macOS.zip` — unzip and move `Mutatis.app` to Applications.
- `SHA256SUMS.txt` — verify your download with `shasum -a 256 -c SHA256SUMS.txt` from the folder containing the assets.

Requirements: **macOS 27 or later**, built for Apple Silicon (arm64) and verified on macOS 27.3.

**Signing / notarization:** the release is **ad-hoc signed** (hardened runtime enabled) but has **no Developer ID signature and is not notarized**. On another Mac, Gatekeeper may therefore refuse to open it the first time. After verifying the SHA-256 checksum, you can explicitly allow it in **System Settings → Privacy & Security → Open Anyway** (or clear the quarantine attribute yourself with `xattr -dr com.apple.quarantine /Applications/Mutatis.app`). Only run builds you trust. MUTATIS will not ask for network access.

Optional engines (LibreOffice for Office → PDF, ffmpeg for MP3/FLAC/MKV/WebM and other non-native audio/video targets, ImageMagick for WebP/JXL/ICO/PSD output, calibre for ebooks) are not bundled. Install them with Homebrew or from their upstream sites; MUTATIS detects them on launch.

### Build from source

Requirements: macOS 27, Xcode 26 or newer with the macOS 27 SDK (the optional icon step uses `ictool` from Xcode's Icon Composer; a CoreGraphics fallback icon template is included). No third-party package downloads are needed.

```bash
git clone https://github.com/TaKroslin/mutatis.git
cd mutatis
swift build                    # debug build
swift test                     # 61 Swift Testing unit tests
scripts/build.sh               # release app bundle at out/Mutatis.app (+ icon + ad-hoc signature)
scripts/smoke.sh               # headless smoke conversions with the built app binary
scripts/make-dmg.sh            # out/MUTATIS-1.3.0-macOS.dmg, .zip and out/SHA256SUMS.txt
```

If `scripts/build.sh` cannot find `ictool`, it falls back to `scripts/make-icon.swift` and `Resources/AppIcon-Fallback.png`; the bundled developer build uses Icon Composer's `ictool`.

### Command-line usage

The app binary doubles as a headless CLI (useful for automation and the smoke test):

```bash
out/Mutatis.app/Contents/MacOS/Mutatis --convert a.heic --to jpeg
out/Mutatis.app/Contents/MacOS/Mutatis --convert a.pdf --to png --dpi 300
out/Mutatis.app/Contents/MacOS/Mutatis --targets a.png a.md
out/Mutatis.app/Contents/MacOS/Mutatis --list
out/Mutatis.app/Contents/MacOS/Mutatis --version
```

Add `--out <dir>` to choose an output directory and `--quality 0.9` for lossy targets. Outputs are printed one path per line.

## Privacy

- **No uploads, accounts, analytics or telemetry.** The source contains no URLSession / networking client and no server endpoint; file conversion is performed by Apple system frameworks and optional local CLI processes.
- Files never leave the machine through MUTATIS. Example files, temporary Office profiles (`/tmp/mutatis-lo-profile`) and intermediate PDFs used during PDF merging stay local and are cleaned up.
- Notification banners contain the output filename and destination folder name so that clicking can reveal the file in Finder; notification delivery is handled by macOS.
- External engines are ordinary local executables that you choose to install; they may have their own behaviour and network features unrelated to MUTATIS. MUTATIS invokes them with explicit input/output paths and does not send files to any server.
- The INSPECTOR only reads metadata from files you add.

## Third-party acknowledgements

MUTATIS's shake-ring code path, Shelf and parts of its Edit engine are adapted from **SATF** by Tran Minh Khoi (MIT License) — not just inspired by it. The original copyright notice and the full MIT text are preserved in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and in the source headers. No other third-party source is vendored.

Optional external tools invoked when installed (not distributed with MUTATIS):

| Project | Repository | License (verify upstream) | Used for |
|---|---|---|---|
| SATF | https://github.com/tran-minh-khoi/SATF | MIT (Copyright © 2026 Tran Minh Khoi) | Adapted: shake detection, global hotkey, floating panel base, radial interaction flow, Shelf model/drag structure, edit-action approaches |
| FFmpeg | https://github.com/FFmpeg/FFmpeg | LGPL-2.1+ by default; GPL-2.0+ for `--enable-gpl` builds | Non-native audio outputs, additional video containers, audio extraction |
| LibreOffice | https://github.com/LibreOffice/core | MPL-2.0 (some components other licenses; see `COPYING.MPL`, `COPYING`, `COPYING.LGPL`) | Office / ODF → PDF via `soffice --headless` |
| ImageMagick | https://github.com/ImageMagick/ImageMagick | ImageMagick License | WebP / JPEG XL / ICO / PSD output from images and PDFs |
| calibre | https://github.com/kovidgoyal/calibre | GPL-3.0 | EPUB / MOBI / AZW3 conversion via `ebook-convert` |
| pandoc (tests only) | https://github.com/jgm/pandoc | GPL-2.0-or-later (see upstream) | Creates a sample EPUB for `scripts/smoke.sh` when present |

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the detailed audit: versions, usage, modifications, full SATF MIT text and license considerations.

## License

MUTATIS is released under the **MIT License** — see [LICENSE](LICENSE). Copyright © 2026 Takion Kroslin.

Third-party components remain under their own licenses as described above. SATF is MIT; the optional external tools are not part of this repository or its release artefacts.

## Limitations and roadmap

**Current limitations (verified in 1.3.0):**
- macOS 27 only; release artefact is arm64. Not Developer ID signed and not notarized (see Installation).
- Optional engines are not bundled; without them, affected formats are hidden from the format picker / ring. If installed in non-standard paths they may not be found.
- M4A output always routes to AVFoundation; there is no ffmpeg fallback specifically for M4A when AVFoundation cannot read a container.
- No PDF → Office, no audio → video, no directory recursion, no cloud sync.
- Interface text is Simplified Chinese only. The application bundle is built and tested on macOS 27.3; automated UI tests are not included (the conversion core has 61 unit tests and the CLI smoke suite; some UI paths are exercised via self-test environment variables).
- Shake detection only reacts to files dragged from apps that put file URLs on `NSPasteboard(name: .drag)` (Finder, and most file managers). Some third-party apps use custom drag types and may not work.
- Editing supports the listed image formats; WebP/JXL/ICO/PSD inputs are converted via ImageIO/ImageMagick but are not editable in the ring. Animated GIF frames are not preserved as animation by edit actions.

**Possible future work (not implemented):** Developer ID signing and notarization, additional UI languages, an in-app engine setup helper, finer-grained undo for edits, more PDF editing actions. These are ideas only — they are not part of 1.3.0.

## Contributing

Bug reports and focused pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first. In short: build and test with the commands above, keep core logic in `MutatisCore` testable, add tests for routing/editing changes, and preserve third-party notices when adapting code. All contributions are accepted under the repository's MIT license.

## Changelog

See [CHANGELOG.md](CHANGELOG.md). Earlier public releases (v1.0.0 and v1.1.0) were published under the former **Conv** name; v1.3.0 is the first MUTATIS release.

## Project layout

```
Sources/MutatisCore/          Pure logic, no UI
  Format.swift                Format model, CapabilityMatrix, routing
  Converter.swift             Grouped execution and progress
  Job.swift                   Job model, conversion options, output naming
  RadialPlan.swift            Ring categories, edit actions, copy / shelf planning
  RadialHover.swift           Ring geometry, safe-triangle fan, hysteresis, hover state machine
  Engines/                    ImageIO, PDF, TextPDF, Vision OCR, Media, CLI, EditEngine
Sources/Mutatis/              SwiftUI interface and CLI entry point
  MutatisApp.swift            App entry, menu bar, AppDelegate, shake / hotkey wiring
  AppModel.swift              Queue and preferences
  Views/                      Main window, control bar, inspector, settings
  Radial/                     Shake detector, glass-bead ring, hotkey recorder, system notifications
  Shelf/                      Shelf model, floating panel, drag-out / sharing
Tests/MutatisCoreTests/       61 Swift Testing tests
scripts/                      Icon, build, DMG/ZIP packaging, smoke test
Resources/                    Info.plist, Icon Composer icon document, fallback icon
docs/screenshots/             Real captures of the running app
THIRD_PARTY_NOTICES.md        Audit and license notices
```

## A note on the name

*Mutatis mutandis* — “with the necessary changes having been made.” A fitting phrase for a tool whose entire job is to change one thing while keeping everything else intact. **Change, as it should be.**
