// swift-tools-version:5.10
import PackageDescription

// Cra's decisions that need no window and no Chromium: models, Arc import mapping, layout
// arithmetic. A package of its own so `swift test --package-path Packages/CraCore` builds
// and runs without vendor/engine (a target in the root package would need the engine first).
// Linux has no Compression framework, so CraCore inflates shared links through the system's zlib there.
#if os(Linux)
let linuxTargets: [Target] = [
    .systemLibrary(name: "CZlib", pkgConfig: "zlib", providers: [.apt(["zlib1g-dev"])]),
]
let linuxDependencies: [Target.Dependency] = ["CZlib"]
// Test files that don't compile on Linux yet: docs/linux/cracore-tests.md says why for each.
let linuxExcludedTests: [String] = [
    "BoostSparksTests.swift",
    "CommandBarTypeTests.swift",
    "DateComparisonTests.swift",
    "DirectoryEntryTests.swift",
    "LibraryRailIconsTests.swift",
    "LittleWindowRaiseTests.swift",
    "MCPBlockerTests.swift",
    "MCPSnapshotDiffTests.swift",
    "MCPSnapshotTests.swift",
    "LiveFolderPluginArchiveTests.swift",
    "MobileAppIconAssetsTests.swift",
    "MobilePullHapticsTests.swift",
    "ShortcutsSmileyTests.swift",
    "SiteControlCenterMotionTests.swift",
    "SiteControlsGlyphTests.swift",
    "StandardNetworkRulesTests.swift",
]
#else
let linuxTargets: [Target] = []
let linuxDependencies: [Target.Dependency] = []
let linuxExcludedTests: [String] = []
#endif

let package = Package(
    name: "CraCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "CraCore", targets: ["CraCore"]),
    ],
    targets: [
        .target(name: "CraCore", dependencies: linuxDependencies),
        .testTarget(name: "CraCoreTests", dependencies: ["CraCore"], exclude: linuxExcludedTests,
                    resources: [.copy("Fixtures")]),
    ] + linuxTargets,
    swiftLanguageVersions: [.v5]
)
