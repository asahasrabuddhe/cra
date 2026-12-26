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
#else
let linuxTargets: [Target] = []
let linuxDependencies: [Target.Dependency] = []
#endif

let package = Package(
    name: "CraCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "CraCore", targets: ["CraCore"]),
    ],
    targets: [
        .target(name: "CraCore", dependencies: linuxDependencies),
        .testTarget(name: "CraCoreTests", dependencies: ["CraCore"], resources: [.copy("Fixtures")]),
    ] + linuxTargets,
    swiftLanguageVersions: [.v5]
)
