// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "CallKitShared",
    platforms: [.iOS(.v16)],
    products: [
        .library(
            name: "CallKitShared",
            targets: ["CallKitShared"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/voximplant/ios-sdk-releases.git", .upToNextMinor(from: "3.5.0")),
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.63.2"),
    ],
    targets: [
        .target(
            name: "CallKitShared",
            dependencies: [
                .product(name: "VoximplantCore", package: "ios-sdk-releases"),
                .product(name: "VoximplantCalls", package: "ios-sdk-releases"),
            ],
            path: "Sources",
            exclude: [
                // CallKit looks this filename up in the app bundle, so the CallKit apps copy it.
                "Resources/noisecollector-beam.aiff",
            ],
            resources: [.process("Resources/Assets.xcassets")],
            linkerSettings: [
                .linkedFramework("CallKit"),
                .linkedFramework("PushKit"),
            ],
            plugins: [.plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins")]
        ),
    ]
)
