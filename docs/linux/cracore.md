# CraCore on Linux: spike results

A spike on the `linux-spike` branch, 26 Dec 2026: does CraCore build on Linux, and do its tests run there?
Measured on Ubuntu 24.04 (arm64, an OrbStack machine) with Swift 6.4.4. This file is the record; the code on the
branch is a spike and not ready for upstream as it is.

## Result

- **CraCore builds on Linux.** `scripts/linux/test-cracore.sh build` ends in "Build complete".
- **Its tests run.** `scripts/linux/test-cracore.sh test` ran 6,822 tests in 1,048 suites. 16 test functions failed,
  in 15 test files, with 1,953 recorded issues. 1,738 of the issues are one parameterized test
  (`MCPAgentPresenceTests.aSplitTilesFaceKeepsClearOfEveryPanesIcon`) and 163 are another
  (`CommandBarScoreTests.unicodeScoresAsStringsDo`).
- **The Mac is as it was.** On the same branch `swift build --build-tests` passes on macOS and `swift test` runs
  7,242 tests with 7 issues, all in `AppIconGridTests` and `AppIconCatalogTests`. The same 7 show on the commit
  the branch started from (4931cbbcd) on the same Mac.
- **41 of 893 test files don't run on Linux yet.** 25 need a module Swift on Linux doesn't have and are inside
  `#if canImport(...)`. 16 are excluded in `Package.swift` (`linuxExcludedTests`).

## What it took

1. **CoreGraphics imports.** 191 source files and 175 test files import CoreGraphics. Each import is now inside
   `#if canImport(CoreGraphics)`, with `import Foundation` otherwise: Foundation on Linux has `CGFloat`, `CGPoint`,
   `CGSize` and `CGRect`.
2. **Types Foundation on Linux lacks**, written for Linux under `Packages/CraCore/Sources/CraCore/Linux/`, each
   inside `#if !canImport(...)` so Apple builds don't compile them:
   - `Geometry.swift`: `CGVector`, `CGAffineTransform` and `applying(_:)` on points, sizes and rectangles.
   - `Paths.swift`: `CGPath` and `CGMutablePath` as a list of segments, with the calls CraCore makes
     (lines, curves, arcs, rounded rectangles, ellipses, `contains`, bounding boxes). `subtracting` and `union`
     put both outlines in one path, which draws the same picture only when one shape lies inside the other.
   - `RelativeDates.swift`: `RelativeDateTimeFormatter`, English only.
   - `RawDeflate.swift`: raw DEFLATE through the system's zlib, for `NSData.compressed(using: .zlib)` and the
     Compression framework's streams. `Package.swift` adds a `CZlib` system library target on Linux only.
   - `BooleanNumbers.swift`: `CFGetTypeID` and `CFBooleanGetTypeID` for telling a JSON boolean from a number.
   - `UnfairLock.swift`: `OSAllocatedUnfairLock` on an `NSLock`.
   - `FileCoordination.swift`: `NSFileCoordinator` that runs its block at once.
3. **Linux branches in files that needed one:**
   - `EaselShareLink`, `SharedBoost`: inflate through zlib.
   - `MCPUploadCopy`: no clone (`fclonefileat` is macOS's), and `st_mtim` for `st_mtimespec`.
   - `DirectoryEntry`: the name's length from its NUL (`dirent` has no `d_namlen`).
   - `DevToolsPipeDescriptors`: a descriptor's path from `/proc/self/fd` (no `F_GETPATH`).
   - `CalendarPreview`: links by a regular expression (no `NSDataDetector`).
   - `ProtectedVideos`: no SameSite on cookies (no `HTTPCookieStringPolicy`).
   - `SettingsMerge`: equality through `NSArray` (a Swift value doesn't cast to an object).
   - `UnspacedScript`: two characters a word (Foundation on Linux can't enumerate by words).
   - `L10nCatalog`: plural forms skip the `.stringsdict` bundle, because `Bundle.localizedString(forKey:)`
     crashes on one there.
   - `UpdateChannel`, `UBlockOrigin`: `import FoundationXML`. `ProtectedVideos`: `import FoundationNetworking`.
   - `LiveFolderPluginArchive`, `LiveFolderPluginProcess`, `MCPUploadCopy`: `Glibc` for `Darwin`.
   - `ContentCapture`: `CGFloat(n.doubleValue)` for `CGFloat(truncating:)`, on every system.
4. **Mac-only for now:** `SiteControlsGlyph`'s outline (it strokes paths into outlines and combines them) and
   `LibraryRailIcons.draw` (it draws into a `CGContext`).

## Tests that fail on Linux

| Test file | Failing | Why, as far as the spike looked |
|---|---|---|
| `MCPAgentPresenceTests` | 1 test, 1,738 cases | `CGRect.intersects` is true on Linux for two rectangles that only touch (checked with a probe: a 10 pt square at 0 and one at x 10), and the test's expectations pass on the Mac, where it is false. Any CraCore layout that asks whether rectangles overlap can differ the same way. |
| `CommandBarScoreTests` | 1 test, 163 cases | Not looked into. |
| `ChromiumLocaleTests`, `AppLocalizationsTests` | 2 tests, 24 cases | Not looked into. Both pick a language from a preferred list. |
| `L10nTests`, `LocalizedTextTests`, `DownloadRowTests` | 4 tests | They expect ages and counts in other languages. The Linux `RelativeDateTimeFormatter` writes English only, and plural forms skip `.stringsdict`. |
| `MemberCardTiltTests` | 1 test | Not looked into. It checks a rectangle against a drawn one. |
| `WindowCoverageTests` | 1 test | Not looked into. |
| `AppIconCatalogTests` | 1 test | Compiles the icon with Apple's tools. It fails on the Mac used here too. |
| `DataFolderPathTests` | 1 test | Expects `/tmp` to resolve to `/private/tmp`, as on macOS. |
| `DevToolsPipeDescriptorsTests` | 1 test | Expects a file macOS itself holds open at launch. |
| `ModelFixtureTests` | 1 test | `NSDictionary` equality on a loaded fixture. Not looked into. |
| `ArcThemeImportTests` | 1 test | A theme's colours differ. Not looked into. |
| `MobileTests` | 1 test | A zone on the iPhone's bottom bar. Not looked into. |

## Test files that don't run on Linux

Inside `#if canImport(...)` (25): 13 need JavaScriptCore, 3 WebKit, 3 SQLite3, 2 Compression, and one each
CryptoKit, ImageIO, CoreText and Darwin.

Excluded in `Package.swift` (16):

- Need real CoreGraphics drawing or path stroking: `BoostSparksTests`, `CommandBarTypeTests`,
  `LibraryRailIconsTests`, `MobileAppIconAssetsTests`, `ShortcutsSmileyTests`, `SiteControlCenterMotionTests`,
  `SiteControlsGlyphTests`.
- Test macOS itself: `LittleWindowRaiseTests` (window server keys), `LiveFolderPluginArchiveTests` (the type is
  macOS-only), `DateComparisonTests` (`dladdr`), `DirectoryEntryTests` (`d_namlen`).
- Call CoreFoundation's boolean check directly: `MCPSnapshotTests`, `MCPSnapshotDiffTests`.
- Hangs: `MCPBlockerTests`. A notification observer on `OperationQueue.main` waits for a main queue that nothing
  runs under `swift test` on Linux.
- Use a type from a file above: `StandardNetworkRulesTests`. Not looked into: `MobilePullHapticsTests`.

## How to run it

In an OrbStack machine (or any Ubuntu 24.04 or Arch box), from the checkout:

    scripts/linux/setup-vm.sh              # Swift's packages and a toolchain through swiftly
    scripts/linux/test-cracore.sh build
    scripts/linux/test-cracore.sh test

## Not done in this spike

- Arch Linux: `setup-vm.sh` has a pacman branch that has not been run. OrbStack could not make an Arch machine on
  26 Dec (`orb create arch` stopped on an openssl and systemd package conflict).
- A desktop in the machine: `scripts/linux/setup-desktop.sh` is written and has not been run.
- The engine layer on Linux (a Chromium build with Cra's patches and a bare window): not started.
