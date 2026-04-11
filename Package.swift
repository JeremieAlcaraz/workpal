// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WorkPal",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "WorkPal",
            targets: ["WorkPal"]
        )
    ],
    targets: [
        .executableTarget(
            name: "WorkPal"
        )
    ]
)
