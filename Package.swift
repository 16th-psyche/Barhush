// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Tidybar",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "MenuBarShim"),
        .executableTarget(
            name: "Tidybar",
            dependencies: ["MenuBarShim"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "TidybarTests",
            dependencies: ["Tidybar"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
