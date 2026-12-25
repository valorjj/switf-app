// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mongle",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MongleCore"),
        .executableTarget(name: "Mongle", dependencies: ["MongleCore"]),
        .executableTarget(name: "AssetGen"),
        .testTarget(name: "MongleCoreTests", dependencies: ["MongleCore"]),
    ],
    swiftLanguageModes: [.v5]
)
