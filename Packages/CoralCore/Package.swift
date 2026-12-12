// swift-tools-version: 6.0
import PackageDescription
import Foundation

// The Android bridge build (android/build-bridge.sh) sets CORAL_ANDROID: SwiftPM's generated
// Bundle.module accessor imports full Foundation, which would link ICU's 34 MB of data, and
// Android reads key-help.json from the app's assets instead.
let android = ProcessInfo.processInfo.environment["CORAL_ANDROID"] != nil

let package = Package(
    name: "CoralCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "CoralMath", targets: ["CoralMath"]),
        .library(name: "CoralEngine", targets: ["CoralEngine"])
    ],
    targets: [
        .target(
            name: "CoralMath",
            path: "Sources/CoralMath"
        ),
        .target(
            name: "CoralEngine",
            dependencies: ["CoralMath"],
            path: "Sources/CoralEngine",
            exclude: android ? ["Help/key-help.json"] : [],
            resources: android ? [] : [.copy("Help/key-help.json")]
        ),
        .testTarget(
            name: "CoralMathTests",
            dependencies: ["CoralMath"],
            path: "Tests/CoralMathTests"
        ),
        .testTarget(
            name: "CoralEngineTests",
            dependencies: ["CoralEngine", "CoralMath"],
            path: "Tests/CoralEngineTests"
        )
    ]
)
