// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StorageWise",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "StorageWiseCore",
            targets: ["StorageWiseCore"]
        )
    ],
    targets: [
        .target(
            name: "StorageWiseCore",
            path: "Shared"
        )
    ]
)
