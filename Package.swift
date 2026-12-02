// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TaskManager",
    defaultLocalization: "de",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TaskManagerCore",
            targets: ["TaskManagerCore"]
        ),
        .executable(
            name: "TaskManagerApp",
            targets: ["TaskManagerApp"]
        )
    ],
    targets: [
        .target(
            name: "TaskManagerCore",
            path: "Sources/TaskManagerCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "TaskManagerApp",
            dependencies: ["TaskManagerCore"],
            path: "Sources/TaskManagerApp",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "TaskManagerTests",
            dependencies: ["TaskManagerCore"],
            path: "Tests/TaskManagerTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
