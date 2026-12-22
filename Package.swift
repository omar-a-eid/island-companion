// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IslandCompanion",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "IslandCompanion", targets: ["IslandCompanion"]),
        .library(name: "PlayerBridge", type: .dynamic, targets: ["PlayerBridge"])
    ],
    dependencies: [.package(url: "https://github.com/batoulapps/adhan-swift.git", exact: "1.5.0")],
    targets: [
        .executableTarget(name: "IslandCompanion", dependencies: [.product(name: "Adhan", package: "adhan-swift")]),
        .target(name: "PlayerBridge", linkerSettings: [.linkedFramework("Foundation"), .linkedFramework("ImageIO")]),
        .testTarget(name: "IslandCompanionTests", dependencies: ["IslandCompanion"])
    ]
)
