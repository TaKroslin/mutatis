# Contributing to MUTATIS

Thanks for helping. MUTATIS is a small native macOS app; focused fixes and thoughtful improvements are more useful than large rewrites.

## Before you start

- MUTATIS targets **macOS 27** and is built with SwiftPM (`swift-tools-version: 6.0`, targets use Swift 5 language mode). Xcode 26+ with the macOS 27 SDK is required for a full release build.
- There are **no SwiftPM dependencies**. Keep it that way unless there is a strong reason and the dependency's license is compatible with MIT.
- UI copy is currently Simplified Chinese. If you add strings, keep the existing tone clear and restrained; English localisation is a future task, not a current feature.
- The project is licensed under **MIT** (see `LICENSE`). By contributing you agree your contribution is provided under the same license. Third-party code must be attributed and license-compatible.

## Build and test

```bash
swift build
swift test                  # core unit tests (Swift Testing)
scripts/build.sh            # release app -> out/Mutatis.app
scripts/smoke.sh            # real conversions via the app's CLI mode
scripts/make-dmg.sh         # DMG + ZIP + SHA256SUMS in out/
```

`scripts/smoke.sh` exercises the actual engine routes with sample files. It skips routes whose optional engine is not installed, so check the script output rather than assuming every route ran.

## Where code belongs

- **`Sources/MutatisCore`** — pure logic, no AppKit/SwiftUI: format routes (`Format.swift`), conversion grouping, output naming, radial planning and hover geometry, image/PDF/text/OCR/media/CLI/edit engines. New routing or edit behaviour should live here with tests in `Tests/MutatisCoreTests`.
- **`Sources/Mutatis`** — SwiftUI/AppKit: main window, inspector, settings, radial glass-bead UI, shelf, app delegate, menu bar, notifications. Keep the UI thin and delegate decisions to `MutatisCore` where practical.
- **`scripts/`** — reproducible build, packaging and smoke-test tooling. Avoid machine-specific paths or credentials.
- **`Resources/`** — `Info.plist` and the Icon Composer document (`AppIcon.icon`). The icon pipeline is `scripts/make-icon.sh` (ictool) with `Resources/AppIcon-Fallback.png` as fallback.

## Guidelines

- Add or update tests for capability-matrix, hover-state, edit-engine and output-naming changes. UI-only changes should include a brief manual verification note.
- Do not change `CFBundleIdentifier`, version/build numbers or bundle identifiers without discussing compatibility.
- Do not add networking, telemetry, accounts or upload paths — MUTATIS is local-first by design.
- Keep `THIRD_PARTY_NOTICES.md` and `Sources/Mutatis/Radial/ATTRIBUTION.md` accurate if you adapt more third-party code. Include the upstream URL, commit/tag and license.
- Never commit build output (`out/`, `.build/`), personal files, tokens, certificates or machine-specific paths.
- For bug reports, include the macOS version, app version (visible in Settings footer or `Mutatis --version`), steps to reproduce, what you expected and what happened. Screenshots should show only the app and synthetic/safe files.

## Pull request flow

1. Fork the repository or create a topic branch from `main`.
2. Keep commits small and explain the user-visible change in the PR description.
3. Run `swift test` and the relevant parts of `scripts/smoke.sh`; note any skipped checks.
4. Update `README.md` / `README.zh-CN.md` and `CHANGELOG.md` when behaviour or setup changes.
5. The maintainer reviews and merges; releases are tagged `vX.Y.Z` from `main`.

## Reporting security or privacy issues

MUTATIS processes files locally and contains no network stack. If you find a path where files or metadata leave the machine unexpectedly, or a bug that risks overwriting user files, please report it privately to the maintainer (see the GitHub profile) before opening a public issue.
