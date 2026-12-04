// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LingoBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "LingoBarCore", targets: ["LingoBarCore"]),
        .executable(name: "LingoBar", targets: ["LingoBarApp"])
    ],
    targets: [
        .target(
            name: "LingoBarCore",
            path: "Sources/LingoBarCore"
        ),
        .executableTarget(
            name: "LingoBarApp",
            dependencies: ["LingoBarCore"],
            path: "Sources/LingoBarApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("NaturalLanguage"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "LingoBarCoreTests",
            dependencies: ["LingoBarCore"],
            path: "Tests/LingoBarCoreTests"
        )
    ]
)
