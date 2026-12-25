// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Bori",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "BoriCore"),
        .executableTarget(name: "Bori", dependencies: ["BoriCore"]),
        .testTarget(name: "BoriCoreTests", dependencies: ["BoriCore"]),
    ],
    swiftLanguageModes: [.v5]
)
