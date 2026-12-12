// swift-tools-version: 6.0
import PackageDescription

// JNI bridge: Kotlin passes CalcAction JSON in and gets display state JSON back.
let package = Package(
    name: "CoralBridge",
    products: [
        .library(name: "CoralBridge", type: .dynamic, targets: ["CoralBridge"])
    ],
    dependencies: [
        .package(path: "../../Packages/CoralCore")
    ],
    targets: [
        .target(name: "CJNI"),
        .target(
            name: "CoralBridge",
            dependencies: ["CJNI", .product(name: "CoralEngine", package: "CoralCore")]
        )
    ]
)
