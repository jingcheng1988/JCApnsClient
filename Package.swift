// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "JCApnsClient",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "JCApnsClient",
            path: "Sources/JCApnsClient"
        ),
        .testTarget(
            name: "JCApnsClientTests",
            dependencies: ["JCApnsClient"],
            path: "Tests/JCApnsClientTests"
        )
    ]
)
