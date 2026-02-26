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
    dependencies: [
        .package(url: "https://github.com/apple/swift-testing.git", exact: "6.2.3")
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
            ]
        )
    ]
)
