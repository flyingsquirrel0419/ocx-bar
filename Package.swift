// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "OCXBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "OCXBar", targets: ["OCXBar"])
    ],
    targets: [
        .executableTarget(
            name: "OCXBar",
            path: "Sources/OCXBar",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
