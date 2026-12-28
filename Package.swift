// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FreeTouchTool",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GestureCore", path: "Sources",
                exclude: ["App.swift", "Editor.swift", "Settings.swift", "Runtime.swift"]),
        .testTarget(name: "GestureTests", dependencies: ["GestureCore"], path: "Tests")
    ]
)
