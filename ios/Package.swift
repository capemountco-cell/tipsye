// swift-tools-version:5.9
// Lets the platform-independent logic be tested with `swift test`, no Xcode needed.
import PackageDescription

let package = Package(
    name: "TipsyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "TipsyCore", path: "Core"),
        .testTarget(name: "TipsyCoreTests", dependencies: ["TipsyCore"], path: "CoreTests"),
    ]
)
