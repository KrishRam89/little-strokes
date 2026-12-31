// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EthiTypingApp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "EthiCore",
            targets: ["EthiCore"]
        ),
        .executable(
            name: "EthiTypingApp",
            targets: ["EthiTypingApp"]
        )
    ],
    targets: [
        .target(
            name: "EthiCore",
            path: "Sources/EthiCore"
        ),
        .executableTarget(
            name: "EthiTypingApp",
            dependencies: ["EthiCore"],
            path: "Sources/EthiTypingApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("QuartzCore")
            ]
        ),
        .testTarget(
            name: "EthiCoreTests",
            dependencies: ["EthiCore"],
            path: "Tests/EthiCoreTests"
        )
    ]
)
