// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WorkPal",
    platforms: [
        .macOS(.v14) // ou ta version macOS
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
