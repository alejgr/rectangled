// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "rectangled",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "rectangled", targets: ["rectangled"])],
    dependencies: [.package(url: "https://github.com/LebJe/TOMLKit.git", exact: "0.6.0")],
    targets: [
        .target(name: "RectangledCore", dependencies: [.product(name: "TOMLKit", package: "TOMLKit")]),
        .target(name: "RectangledPlatform", dependencies: ["RectangledCore"]),
        .executableTarget(name: "rectangled", dependencies: ["RectangledCore", "RectangledPlatform"]),
        .testTarget(name: "RectangledCoreTests", dependencies: ["RectangledCore"]),
        .executableTarget(name: "GenerateTemplate", dependencies: ["RectangledCore"], path: "Tools/GenerateTemplate"),
        .executableTarget(name: "BenchDriver", dependencies: ["RectangledPlatform"], path: "Tools/BenchDriver")
    ]
)
