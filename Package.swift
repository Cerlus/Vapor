// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Vapor",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Vapor", path: "Sources/Vapor")
    ]
)
