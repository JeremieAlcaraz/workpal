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
    dependencies: [
        .package(url: "https://github.com/apple/swift-testing.git", from: "0.12.0")
    ],
    targets: [
        .executableTarget(
            name: "WorkPal"
        ),
        .testTarget(
            name: "WorkPalTests",
            dependencies: [
                "WorkPal",
                .product(name: "Testing", package: "swift-testing")
            ],
            path: "Tests/WorkPalTests"
        )
    ]
)
