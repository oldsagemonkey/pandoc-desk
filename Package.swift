// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PandocDesk",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "PandocDesk", targets: ["PandocDesk"])],
    targets: [
        .target(name: "PandocCore"),
        .executableTarget(name: "PandocDesk", dependencies: ["PandocCore"])
    ],
    swiftLanguageModes: [.v6]
)
