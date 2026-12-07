// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "M908Studio",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "M908Core", targets: ["M908Core"]),
        .executable(name: "m908ctl", targets: ["m908ctl"]),
        .executable(name: "M908Studio", targets: ["M908Studio"]),
    ],
    targets: [
        .target(
            name: "M908Core",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .executableTarget(
            name: "m908ctl",
            dependencies: ["M908Core"],
            linkerSettings: [
                .linkedFramework("AppKit"),
            ]
        ),
        .executableTarget(
            name: "M908Studio",
            dependencies: ["M908Core"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .testTarget(
            name: "M908CoreTests",
            dependencies: ["M908Core"]
        ),
    ]
)
