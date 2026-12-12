// swift-tools-version: 6.0
import PackageDescription

// Kotlin talks to the Swift engine through this package.
// CoralBridgeCore: the JSON API (actions in, display state out); builds and tests on macOS.
// CoralBridge: the JNI exports for com.coralrpn.bridge.CoralBridge; Android only.
let package = Package(
    name: "CoralBridge",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CoralBridge", type: .dynamic, targets: ["CoralBridge"])
    ],
    dependencies: [
        .package(path: "../../Packages/CoralCore")
    ],
    targets: [
        .target(name: "CJNI"),
        .target(
            name: "CoralBridgeCore",
            dependencies: [.product(name: "CoralEngine", package: "CoralCore")]
        ),
        .target(
            name: "CoralBridge",
            dependencies: ["CJNI", "CoralBridgeCore"],
            linkerSettings: [
                // Google Play requires 16 KB page alignment for native code.
                .unsafeFlags(["-Xlinker", "-z", "-Xlinker", "max-page-size=16384"], .when(platforms: [.android])),
                // The concurrency runtime needs libdispatch. Full Foundation used to bring it in; with
                // FoundationEssentials (no ICU) it has to be linked explicitly, or loading fails on
                // "_dispatch_main_q".
                .linkedLibrary("dispatch", .when(platforms: [.android])),
                .linkedLibrary("BlocksRuntime", .when(platforms: [.android]))
            ]
        ),
        // Golden vectors: fixed key sequences and the exact display the Swift engine gives.
        // Android must reproduce every one (android/app/src/androidTest).
        .target(name: "CoralGolden", dependencies: ["CoralBridgeCore"]),
        .executableTarget(name: "coral-golden", dependencies: ["CoralGolden"]),
        .testTarget(name: "CoralBridgeCoreTests", dependencies: ["CoralBridgeCore", "CoralGolden"])
    ]
)
