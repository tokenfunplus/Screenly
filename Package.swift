// swift-tools-version: 6.0
import Foundation
import PackageDescription

let sdk: Package.Dependency =
    if let path = ProcessInfo.processInfo.environment["SCREENLY_SDK_PATH"] {
        .package(name: "cove-sdk", path: path)
    } else {
        .package(
            url: "https://github.com/tokenfunplus/cove-sdk.git",
            revision: "a3e9f8a228545501b7cc726454710dd7b71cd347")
    }

let package = Package(
    name: "Screenly",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Screenly", targets: ["Screenly"])],
    dependencies: [sdk],
    targets: [
        .target(name: "ScreenlyCore", dependencies: [.product(name: "CoveSDK", package: "cove-sdk")]),
        .executableTarget(name: "Screenly", dependencies: ["ScreenlyCore"]),
        .testTarget(name: "ScreenlyTests", dependencies: ["ScreenlyCore", "Screenly"]),
    ],
    swiftLanguageModes: [.v5]
)
