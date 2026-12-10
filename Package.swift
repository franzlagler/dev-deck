// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DevDeckCore",
    // German is the source language, English the translation (ADR 0013).
    defaultLocalization: "de",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "DevDeckCore", targets: ["DevDeckCore"]),
        .executable(name: "devdeck-mcp", targets: ["devdeck-mcp"]),
    ],
    targets: [
        .target(
            name: "DevDeckCore",
            path: "Core/Sources",
            // highlight.js 11.11.1 (BSD-3-Clause) for syntax highlighting via JavaScriptCore.
            resources: [.copy("Resources/highlightjs"), .copy("Resources/theme-bilder"), .copy("Resources/schriften"), .process("Resources/en.lproj")]
        ),
        .executableTarget(
            name: "devdeck-mcp",
            dependencies: ["DevDeckCore"],
            path: "Helfer"
        ),
        .testTarget(
            name: "DevDeckCoreTests",
            dependencies: ["DevDeckCore"],
            path: "Core/Tests"
        ),
    ]
)
