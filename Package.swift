// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LittleStrokes",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "LittleStrokesCore",
            targets: ["LittleStrokesCore"]
        ),
        .executable(
            name: "LittleStrokes",
            targets: ["LittleStrokes"]
        )
    ],
    targets: [
        .target(
            name: "LittleStrokesCore",
            path: "Sources/LittleStrokesCore"
        ),
        .executableTarget(
            name: "LittleStrokes",
            dependencies: ["LittleStrokesCore"],
            path: "Sources/LittleStrokes",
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
            name: "LittleStrokesCoreTests",
            dependencies: ["LittleStrokesCore"],
            path: "Tests/LittleStrokesCoreTests"
        )
    ]
)
