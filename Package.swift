// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LocalTray",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "LocalTrayCore", targets: ["LocalTrayCore"]),
        .executable(name: "LocalTray", targets: ["LocalTray"]),
    ],
    targets: [
        .target(
            name: "LocalTrayCore",
            path: "Sources/LocalTrayCore"
        ),
        .executableTarget(
            name: "LocalTray",
            dependencies: ["LocalTrayCore"],
            path: "Sources/LocalTray"
        ),
        .testTarget(
            name: "LocalTrayCoreTests",
            dependencies: ["LocalTrayCore"],
            path: "Tests/LocalTrayCoreTests"
        ),
    ]
)
