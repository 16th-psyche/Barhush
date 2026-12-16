// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Barhush",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "MenuBarShim"),
        .executableTarget(
            name: "Barhush",
            dependencies: ["MenuBarShim"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "BarhushTests",
            dependencies: ["Barhush"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
