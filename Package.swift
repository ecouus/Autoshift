// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Autoshift",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Autoshift", targets: ["Autoshift"])
    ],
    targets: [
        .executableTarget(
            name: "Autoshift",
            path: "Sources/Autoshift",
            resources: [.process("Resources")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
