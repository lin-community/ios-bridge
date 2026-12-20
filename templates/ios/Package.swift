// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LinBridge",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "LinBridge",
            targets: ["LinBridge"]
        )
    ],
    targets: [
        // Prebuilt XCFramework produced by templates/ios/build-xcframework.sh
        .binaryTarget(
            name: "LinBridgeFFI",
            path: "Frameworks/LinBridge.xcframework"
        ),
        // Generated idiomatic Swift wrapper (`LinBridge.swift`)
        .target(
            name: "LinBridge",
            dependencies: ["LinBridgeFFI"],
            path: "Sources/LinBridge"
        )
    ]
)
