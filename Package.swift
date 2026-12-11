// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PocketShelf",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "PocketShelf",
            path: "Sources/PocketShelf"
        )
    ]
)
