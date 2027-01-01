// swift-tools-version: 6.0
import Foundation
import PackageDescription

let sdk: Package.Dependency = if let path = ProcessInfo.processInfo.environment["SCREENLY_SDK_PATH"] {
    .package(name: "cove-sdk", path: path)
} else {
    .package(url: "https://github.com/tokenfunplus/cove-sdk.git",
             revision: "95a9b42bbb133d53933223b7451369126352a603")
}

let package = Package(
    name: "Screenly",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Screenly", targets: ["Screenly"])],
    dependencies: [sdk],
    targets: [
        .target(name: "ScreenlyCore", dependencies: [.product(name: "CoveSDK", package: "cove-sdk")]),
        .executableTarget(name: "Screenly", dependencies: ["ScreenlyCore"]),
        .testTarget(name: "ScreenlyTests", dependencies: ["ScreenlyCore", "Screenly"])
    ],
    swiftLanguageModes: [.v5]
)
