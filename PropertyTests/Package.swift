// swift-tools-version: 6.3
import PackageDescription

// Property-based tests for OperatingSystemCommands, kept out of the main
// package: hegel-swift needs macOS 26, and SwiftPM holds a whole package to
// its dependencies' platform floors, so a test dependency there would raise
// the library's macOS 13 floor. Run from this folder with `swift test`.
let package = Package(
    name: "OperatingSystemCommandsPropertyTests",
    platforms: [.macOS(.v26)],
    dependencies: [
        // The checkout this folder is in. Its identity comes from the
        // folder's name, so the checkout must be named OperatingSystemCommands.
        .package(path: ".."),
        .package(url: "https://github.com/velocityzen/hegel-swift", from: "0.53.0"),
        // An independent SHA-256 to check each report's mac against, on Linux too.
        .package(url: "https://github.com/apple/swift-crypto", from: "5.2.0"),
    ],
    targets: [
        .testTarget(
            name: "OSCPropertyTests",
            dependencies: [
                .product(name: "OperatingSystemCommands", package: "OperatingSystemCommands"),
                .product(name: "HegelTesting", package: "hegel-swift"),
                .product(name: "Crypto", package: "swift-crypto"),
            ]
        )
    ]
)
