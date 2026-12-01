// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ClipDock",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ClipDockCore", targets: ["ClipDockCore"]),
        .library(name: "ClipDockUI", targets: ["ClipDockUI"]),
        .executable(name: "ClipDock", targets: ["ClipDock"])
    ],
    targets: [
        .target(
            name: "ClipDockCore",
            path: "Core",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "ClipDockUI",
            dependencies: ["ClipDockCore"],
            path: "UI"
        ),
        .executableTarget(
            name: "ClipDock",
            dependencies: ["ClipDockCore", "ClipDockUI"],
            path: "App"
        ),
        .testTarget(
            name: "ClipDockTests",
            dependencies: ["ClipDockCore", "ClipDockUI"],
            path: "Tests"
        )
    ]
)
