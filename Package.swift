// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FreeTouchTool",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GestureCore", path: ".",
                exclude: ["Manual", "Resources", "Tools", "Tests", "build", "docs",
                          "Sources/App.swift", "Sources/Editor.swift", "Sources/Settings.swift",
                          "Sources/Runtime.swift", "Makefile", "README.md", "AGENTS.md", "LICENSE"],
                sources: ["Sources", "GestureTesting"], swiftSettings: [.define("GESTURE_TESTING")]),
        .testTarget(name: "GestureTests", dependencies: ["GestureCore"], path: "Tests",
                    resources: [.copy("Fixtures")])
    ]
)
