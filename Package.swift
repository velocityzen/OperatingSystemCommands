// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "OperatingSystemCommands",
    platforms: [.macOS(.v13), .iOS(.v16), .tvOS(.v16), .watchOS(.v9), .visionOS(.v1)],
    products: [
        .library(name: "OperatingSystemCommands", targets: ["OSC"])
    ],
    targets: [
        // The reusable library, imported as `OSC`: one folder per protocol on a shared core.
        .target(name: "OSC"),
        .testTarget(
            name: "OSCTests",
            dependencies: ["OSC"]
        ),
    ]
)
