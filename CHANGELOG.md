# Changelog

All notable changes to MUTATIS are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Documentation
- Replaced the two static shake-ring screenshots in both READMEs with `docs/screenshots/radial-demo.gif` — a 30 fps, ~5 s looping screen recording of the real app showing the category ring contracting, the target beads springing out, JPEG being hovered, and the category ring bouncing back on return to the Hub.

## [1.3.0] — 2026-12-19 — First MUTATIS release

This is the first public release under the **MUTATIS** name (previously Conv). It includes the complete shake-to-convert workflow and editing tools developed since the last public Conv release (v1.1.0).

### Added
- **Shake ring**: drag files, shake the mouse (or press the global shortcut) to summon a ring of floating Liquid Glass beads beside the pointer. One level is visible at a time: categories first, then target formats / edit actions. The selected ring contracts; the next ring springs out with an under-damped bounce. Returning to the centre Hub brings the category ring back.
- **Edit actions**: rotate images and PDFs 90°; resize images down to a target long edge; lossy compression; shrink under a target file size; strip EXIF/GPS metadata; stack images vertically; split PDFs into single pages. Outputs are always new files (never overwrite).
- **Copy** direct action (file URLs on the pasteboard).
- **Shelf**: floating "inbox tray" that collects file references; multi-select, range select, ⌘A, drag out a selected group, share, copy all, clear; opens from the ring, the menu bar, or the global shortcut when no drag is in progress.
- **System notifications** via `UserNotifications` for completion / edit completion / failure / copy. Notifications can be swiped away or cleared in Notification Center; clicking a completion notification reveals the outputs in Finder; banners also appear while the app is frontmost.
- **Customisable global shortcut**: record a new combination in Settings → Shake ring; Esc cancels, reset to the default `⌥⇧Space`; conflicts are reported; old registration is suspended while recording.
- **Safe-triangle fan** for hover intent, with angular hysteresis on target boundaries.
- **CLI mode** in the app binary (`--convert`, `--targets`, `--list`, `--version`, `--help`).
- **Quick Look** and **metadata inspector** for queued files.
- 61 Swift Testing unit tests (capability matrix, radial hover state machine, geometry, edit engine) and a 15-check conversion smoke script.
- Post-publication documentation: English and Simplified Chinese README, screenshots, third-party audit, contribution guide, changelog.

### Changed
- **Renamed** the project, app, executable, Swift targets and bundle identifier from Conv / `com.takion.conv` to **MUTATIS** / `com.takion.mutatis`; Swift targets are now `Mutatis`, `MutatisCore`, `MutatisCoreTests`; Preferences keys now use the `mutatis.` prefix.
- **New brand identity and app icon**: white rounded square with the charcoal-and-teal double-peak mark, rendered via Icon Composer's `ictool`; fallback icon added. New window title, menu bar header and settings footer use the MUTATIS name.
- **Ring redesign**: replaced the segmented round dial with a ring of discrete glass beads. Each level's beads are drawn by a single `glassEffect` over a compound `OrbFieldShape`. The bottom tips / footer rail was removed; only the Hub shows progress.
- Ring entry animation is now driven by a stateful `OuterLevelView` (`onAppear` + `onChange`) so the spring pop plays on **every** entry, including the first insertion of the second level.
- Menu bar item no longer hardcodes the shortcut display; settings show the current recorded shortcut.
- App display name and window title are "Mutatis"; Settings footer reads "MUTATIS 1.3.0".
- Release packaging now produces `MUTATIS-1.3.0-macOS.dmg`, `MUTATIS-1.3.0-macOS.zip` and `SHA256SUMS.txt`.

### Fixed
- The second-level target ring sometimes appeared without its pop animation (or appeared already fully grown) because the view was inserted after the state had already changed. Fixed with the stateful `OuterLevelView`.
- The previous custom top-right toast could not be dismissed; replaced by system notifications.
- Removed the redundant bottom tips box from the ring while converting.

### Notes / known limitations in 1.3.0
- Requires macOS 27; release built for arm64.
- Ad-hoc signed only; **not Developer ID signed, not notarized**. See README → Installation.
- Optional conversion engines (LibreOffice, FFmpeg, ImageMagick, calibre) are not bundled.
- Interface strings are Simplified Chinese only.
- M4A output always routes through AVFoundation; other audio/video targets need FFmpeg.

Earlier releases under the former name: **v1.0.0** (2026-12-06) and **v1.1.0** (2026-12-12). See the GitHub Releases page.
