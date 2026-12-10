// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DevDeckCore",
    // English is the source language, German the translation (ADR 0080).
    defaultLocalization: "en",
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
            resources: [.copy("Resources/highlightjs"), .copy("Resources/theme-images"), .copy("Resources/fonts"), .process("Resources/de.lproj")]
        ),
        .executableTarget(
            name: "devdeck-mcp",
            dependencies: ["DevDeckCore"],
            path: "Helper"
        ),
        .testTarget(
            name: "DevDeckCoreTests",
            dependencies: ["DevDeckCore"],
            path: "Core/Tests"
        ),
    ]
)
