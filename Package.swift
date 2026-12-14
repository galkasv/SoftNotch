// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SoftNotch",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SoftNotchCore",
            targets: ["SoftNotchCore"]
        ),
        .executable(
            name: "SoftNotch",
            targets: ["SoftNotch"]
        )
    ],
    targets: [
        .target(
            name: "SoftNotchCore",
            path: "Sources/SoftNotchCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreBluetooth"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("EventKit"),
                .linkedFramework("ImageIO"),
                .linkedFramework("IOKit"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SystemConfiguration")
            ]
        ),
        .executableTarget(
            name: "SoftNotch",
            dependencies: ["SoftNotchCore"],
            path: "Sources/SoftNotch",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "SoftNotchTests",
            dependencies: ["SoftNotchCore"],
            path: "Tests/SoftNotchTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
