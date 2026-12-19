# Third-Party Notices & Open-Source Audit

**Project:** MUTATIS (formerly Conv)
**Audit date:** 2026-12-19
**Target release:** v1.3.0

This document records every third-party open-source project that MUTATIS adapts, invokes, or relies on, how it is used, and the license that governs it. Verification was done against the upstream repositories and their license files on the audit date; no license is assumed from memory alone.

MUTATIS's own code is licensed under the MIT License (see `LICENSE`). The third-party components below remain under their own licenses.

---

## 1. Summary

- **SwiftPM / package dependencies:** none. `Package.swift` declares no `dependencies`; there is no `Package.resolved`; no vendored third-party source directories exist.
- **Embedded third-party libraries or binaries:** none.
- **Adapted third-party source code:** **SATF** (MIT). It is the only project from which code/structure was adapted. Details and the full license are in section 2.
- **Optional external command-line tools** (never bundled, never downloaded by MUTATIS; invoked only if already installed by the user): FFmpeg, LibreOffice, ImageMagick, calibre. `pandoc` is referenced only by the smoke-test script to generate a sample EPUB. See section 3.
- **Apple frameworks / SDK:** used as system frameworks (SwiftUI, AppKit, ImageIO, PDFKit, CoreText, Vision, AVFoundation, UserNotifications, Carbon.HIToolbox, Quartz, UniformTypeIdentifiers, Combine, Foundation). They are not redistributed as open-source dependencies of this repository. See section 4.
- **Brand assets:** the MUTATIS name, wordmark and double-peak mark are the project owner's own brand assets, derived from artwork supplied by the project owner and re-rendered with Apple's Icon Composer. No third-party icon set is used. See section 5.

No unresolved license conflicts were found. See section 6 for compatibility notes and the current licensing review.

---

## 2. Adapted open-source source code

### SATF

| Field | Detail |
|---|---|
| **Project name** | SATF |
| **Repository** | https://github.com/tran-minh-khoi/SATF |
| **Author / copyright holder** | Tran Minh Khoi — `Copyright (c) 2026 Tran Minh Khoi` |
| **Version / commit used** | Upstream `main` at commit `7314e8b97e8432d5771f36a9994493683f3dce06` (the commit tagged `v1.3.2`), inspected 2026-12-19 |
| **License** | MIT License (verified: `LICENSE` in the upstream repository via GitHub API on 2026-12-19) |
| **How MUTATIS uses it** | See the file-level breakdown below |
| **Modifications** | Adapted, rewritten and substantially extended for MUTATIS; not copied unchanged. All MUTATIS-specific UI, Chinese copy, glass-bead ring, geometry/state machine, edit engines, queue and tests are modifications or original additions. |

**File-level attribution (in this repository):**

| MUTATIS file (under `Sources/`) | SATF origin | What was taken / adapted | What MUTATIS changed |
|---|---|---|---|
| `Mutatis/Radial/ShakeDetector.swift` | `ShakeDetector.swift` (and related shared geometry helpers) | Drag event monitoring and directional-reversal shake detection algorithm. | Rebuilt as a self-contained detector; threshold/sensitivity settings and comments adapted; integrated with MUTATIS's own AppDelegate and panel logic. |
| `Mutatis/Radial/GlobalHotKey.swift` | `HotKeyManager.swift` | Carbon `RegisterEventHotKey` approach and handler installation. | Extracted into a small class; added user-recordable `HotKeySpec`, persistence, suspend-while-recording, error reporting; rebuilt for MUTATIS's customisable shortcut. |
| `Mutatis/Radial/FloatingPanel.swift` | `Shared.swift` / `FloatingPanel` | The non-activating floating `NSPanel` configuration pattern. | Adapted to MUTATIS's panel, hit-testing, pointer handling and self-test hooks. |
| `Mutatis/Radial/RadialInteractionView.swift` | `RadialInteractionView` | Overall pointer-interaction structure for a floating radial UI. | Rewritten for the glass-bead model: hit-testing via `RadialGeometry`, safe-triangle logic, commit closure, debug pointer overlay. |
| `Mutatis/Radial/RadialMenuController.swift` | SATF radial controller flow | General flow of showing a radial menu, handling pointer input, executing an action and dismissing. | Substantially rewritten around MUTATIS's `RadialPlan`, queue integration, copy/shelf direct actions, edit actions, system notifications, performance/debug hooks and AppDelegate wiring. |
| `Mutatis/Shelf/Shelf.swift` | `Shelf.swift` | Data-model shape, selection semantics, pasteboard drag-out/share structure. | Rewritten for MUTATIS's "inbox tray" UI and Chinese copy; custom `ShelfItem`/`ShelfController`, inline UI, `FileDragSource`, `WindowDragArea`, `ShelfShare`, `AnchorView`. |
| `MutatisCore/Engines/EditEngine.swift` | Ideas from `Converter.swift` (and related image helpers) | Approaches for rotate / resize / compress / clear metadata / stack / split-style edit operations. | New ImageIO/CoreGraphics implementation for MUTATIS with its own option types, tests and error handling. |
| `Mutatis/MutatisApp.swift` (comments / wiring) | SATF app integration pattern | Comment noting the "open/toggle shelf with the global shortcut when not dragging" pattern. | MUTATIS-specific AppDelegate, status item, menu, notification setup, window lifecycle. |

**SATF's own third-party dependencies** (e.g. its optional external converters or UI add-ons) are not included in this repository and were not ported to MUTATIS. Only SATF's MIT-licensed first-party code was consulted/adapted.

**Upstream MIT License text (preserved):**

```
MIT License

Copyright (c) 2026 Tran Minh Khoi

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

A copy of this notice also lives next to the adapted UI code in `Sources/Mutatis/Radial/ATTRIBUTION.md`, and individual adapted files carry a header comment referencing SATF and the MIT license.

---

## 3. Optional external command-line tools (not bundled)

These are ordinary local executables. MUTATIS does **not** include, link against, download, or redistribute them. It searches for them at runtime (`/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, `/bin`); if absent, affected formats are hidden. Users who install them do so under their own licenses. If anyone chooses to bundle any of these with a future distribution, they must independently comply with that project's license.

| Project | Repository | Author / organization | License (verified upstream on 2026-12-19) | Usage in MUTATIS | Modifications |
|---|---|---|---|---|---|
| FFmpeg | https://github.com/FFmpeg/FFmpeg | FFmpeg project contributors | `LICENSE.md`: most files LGPL-2.1+; optional GPL parts only with `--enable-gpl`, then GPL-2.0+; some MIT/BSD files. Default builds are LGPL-2.1+. | `ffmpeg` subprocess for audio targets other than M4A (MP3, WAV, AAC, FLAC, OGG, Opus, AIFF), video targets MKV/WebM/AVI/TS, and audio extraction via ffmpeg fallbacks. | None. Invoked as an external binary. |
| LibreOffice | https://github.com/LibreOffice/core | The Document Foundation / LibreOffice contributors | Core is primarily MPL-2.0 (see `COPYING.MPL`); some bundled components are under other licenses (see `COPYING`, `COPYING.LGPL`). GitHub's metadata reports GPL-3.0 for the repository as a whole; consult the upstream files for the exact component. | `soffice --headless` for Office/ODF (DOCX, DOC, XLSX, XLS, PPTX, PPT, ODT, ODS) → PDF. | None. Invoked as an external binary. |
| ImageMagick | https://github.com/ImageMagick/ImageMagick | ImageMagick Studio LLC and contributors | ImageMagick License (verified from upstream `LICENSE`; Apache-2.0-style terms). | `magick` for WebP / JPEG XL / ICO / PSD outputs from images and PDFs. | None. Invoked as an external binary. |
| calibre | https://github.com/kovidgoyal/calibre | Kovid Goyal and calibre contributors | GPL-3.0 (verified from upstream `LICENSE`). | `ebook-convert` for EPUB ↔ MOBI ↔ AZW3 conversions. | None. Invoked as an external binary. |
| pandoc | https://github.com/jgm/pandoc | John MacFarlane and contributors | GPL-2.0-or-later (see upstream license). | **Test-only:** `scripts/smoke.sh` optionally calls it to generate a sample EPUB if pandoc and calibre are both installed. Not used by the application at runtime. | None. Invoked by the test script. |

MUTATIS calls these processes with explicit input/output paths. Their own network features, if any, are outside MUTATIS; MUTATIS itself contains no networking code.

---

## 4. Apple system frameworks

MUTATIS is written in Swift and uses frameworks supplied with macOS / the macOS 27 SDK. These are not third-party open-source packages bundled in this repository, and their use is governed by Apple's SDK agreements. They are listed here for transparency:

- **SwiftUI** — windows, settings, lists, controls, Canvas, Liquid Glass APIs (`glassEffect`, `GlassEffectContainer`, `GlassButtonStyle`).
- **AppKit** — `NSApplicationDelegate`, `NSPanel`, `NSStatusItem`, event monitors, `NSPasteboard`, `NSWorkspace`, `NSSharingServicePicker`, `NSGlassEffectView` / `NSGlassEffectContainerView` in the drag overlay.
- **ImageIO / CoreGraphics / UniformTypeIdentifiers** — image decoding/encoding, drawing, format identification.
- **PDFKit / CoreGraphics** — PDF reading, rendering, merging and splitting.
- **CoreText** — paginated text and Markdown → PDF rendering.
- **Vision** — on-device OCR (`VNRecognizeTextRequest`).
- **AVFoundation** — media inspection, AVAssetExportSession-based audio extraction and video container export.
- **UserNotifications** — system notifications.
- **Carbon.HIToolbox** — `RegisterEventHotKey` for the global shortcut.
- **Quartz** — Quick Look preview.
- **Combine / Foundation** — app plumbing.

Build tooling references Apple's Xcode `ictool` (Icon Composer) and system `iconutil` / `sips` / `hdiutil`; these are not redistributed dependencies.

---

## 5. Brand assets and screenshots

- The MUTATIS name, tagline ("Change, as it should be."), wordmark and double-peak mark originate from artwork supplied by the project owner. The mark was extracted from that provided image, cleaned to a transparent 1200×542 PNG and re-rendered as icon artwork for `Resources/AppIcon.icon` using Apple's Icon Composer pipeline. `Resources/AppIcon-Fallback.png` is the rendered 1024 px fallback.
- `docs/screenshots/*.png` are genuine captures of the running MUTATIS 1.3.0 build with synthetic sample files. The plain matte-green backdrop behind the ring and Shelf screenshots is a neutral test backdrop generated for documentation, not a fabricated interface. No third-party screenshot or icon is included.
- MUTATIS previously shipped under the name "Conv" with a different icon; that older branding is not used in the current user-facing documentation.

---

## 6. License compatibility and review

- MUTATIS's existing `LICENSE` is the MIT License (Copyright © 2026 Takion Kroslin). It was already present and **was not selected or replaced during this audit**; choosing a different license requires the owner's explicit approval.
- SATF is MIT-licensed. MIT permits reuse, modification, redistribution and sublicensing provided the copyright and permission notice are preserved. The preserved notice is in section 2 above and in source headers. MIT code can be combined with MUTATIS's MIT-licensed original code. No conflict.
- The optional external tools are not part of this repository or its release artefacts, so their copyleft terms (e.g. calibre's GPL-3.0, ffmpeg's optional GPL parts) do not attach to MUTATIS's own code simply by invoking separately installed executables. If a future distribution bundles any of them, the distributor must meet those licenses' obligations separately (including, for GPL execution, providing corresponding source for the GPL program; for LGPL libraries, relinking rights).
- No third-party code with an unclear or unverified license was found in the repository. If you reuse this project, keep `THIRD_PARTY_NOTICES.md` and the SATF notice intact.

### Practical license options (for the owner's decision — not legal advice)

| | MIT | Apache License 2.0 | GNU GPL v3 |
|---|---|---|---|
| **Attribution** | Keep copyright + permission notice in copies/substantial portions. | Keep notices, NOTICE file if present; state significant changes; mark modified files. | Keep notices; convey license text; state changes. |
| **Modification / redistribution** | Allowed, including sublicensing and closed-source derivatives; no source-disclosure duty. | Allowed; modified files need prominent notices. Patent grant included; patent retaliation clause. | Allowed, but distributing binaries or modified versions requires offering complete corresponding source under GPL-3.0; derivative must remain GPL-3.0. |
| **Patent provisions** | No express patent grant. | Express patent license from contributors; terminates on patent litigation. | Express patent protection; broader copyleft includes patents. |
| **Compatibility with reused components** | Compatible with SATF's MIT (simplest fit). | Compatible with MIT code (MIT can be included in Apache-2.0 work); more formal patent/notice requirements. | Compatible with MIT code, but the combined work would need to be GPL-3.0 (MIT code is one-way compatible into GPL). |
| **Fit for MUTATIS** | Matches the existing LICENSE and the MIT-adapted SATF code. Recommended if no change is needed. | Reasonable if the owner wants an explicit patent grant and NOTICE process; requires replacing LICENSE and adding notices — needs owner approval. | Strong copyleft; would require licensing all MUTATIS code as GPL-3.0 and providing source to users. Not recommended unless that is the stated intent. |

**Recommendation:** keep the existing **MIT** license (already in `LICENSE`). Do not replace `LICENSE` without the owner's explicit approval; no license change was made during this audit.

---

## 7. Outbound distribution notes

- Release artefacts (`MUTATIS-1.3.0-macOS.dmg`, `.zip`) contain only: `Mutatis.app` (this project's compiled binary, `Info.plist`, `AppIcon.icns`, `PkgInfo`), a DMG `Applications` symlink, and checksums. They do **not** contain FFmpeg, LibreOffice, ImageMagick, calibre, SATF source, or build intermediates.
- The app binary is ad-hoc signed (`codesign --force --sign - --options runtime`) and is **not** signed with an Apple Developer ID and **not** notarized.
- Ensure `THIRD_PARTY_NOTICES.md` and `LICENSE` remain in the repository and are referenced by the release notes.
