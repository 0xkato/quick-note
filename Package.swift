// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickNote",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "QuickNote"),
        .testTarget(name: "QuickNoteTests", dependencies: ["QuickNote"])
    ]
)
