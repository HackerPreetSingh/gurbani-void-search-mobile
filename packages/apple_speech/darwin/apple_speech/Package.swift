// swift-tools-version: 5.9
// Swift Package Manager manifest (the app has SPM enabled). CocoaPods builds use
// ../apple_speech.podspec with the same sources.

import PackageDescription

let package = Package(
    name: "apple_speech",
    platforms: [
        .iOS("13.0"),
        .macOS("10.15"),
    ],
    products: [
        .library(name: "apple-speech", targets: ["apple_speech"]),
    ],
    targets: [
        .target(name: "apple_speech"),
    ]
)
