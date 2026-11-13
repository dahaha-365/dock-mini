// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DockMini",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DockMini", targets: ["DockMini"])
    ],
    targets: [
        .executableTarget(
            name: "DockMini",
            path: "DockMini",
            exclude: ["Resources"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("WebKit")
            ]
        ),
        .testTarget(
            name: "DockMiniTests",
            dependencies: ["DockMini"],
            path: "Tests/DockMiniTests"
        )
    ]
)
