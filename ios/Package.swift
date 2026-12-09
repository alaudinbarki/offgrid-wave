// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OffGridWave",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [
        .library(name: "OffGridWave", targets: ["OffGridWave"]),
    ],
    targets: [
        .target(name: "OffGridWave"),
        .testTarget(name: "OffGridWaveTests", dependencies: ["OffGridWave"]),
    ]
)
