// swift-tools-version: 6.0
import PackageDescription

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
            resources: [.copy("Help/key-help.json")]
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
