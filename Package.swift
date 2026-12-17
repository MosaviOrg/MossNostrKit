// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MossNostrKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v11)
    ],
    products: [
        .library(
            name: "MossNostrKit",
            targets: ["MossNostrKit"]
        ),
        .library(
            name: "MossNostrKitRelay",
            targets: ["MossNostrKitRelay"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/GigaBitcoin/secp256k1.swift.git",
            .upToNextMinor(from: "0.19.0")
        ),
        .package(
            url: "https://github.com/krzyzanowskim/CryptoSwift.git",
            from: "1.9.0"
        ),
        .package(
            url: "https://github.com/planetary-social/logger-ios.git",
            from: "1.1.0"
        )
    ],
    targets: [
        .target(
            name: "MossNostrKit",
            dependencies: [
                .product(name: "secp256k1", package: "secp256k1.swift"),
                "CryptoSwift"
            ]
        ),
        .target(
            name: "MossNostrKitRelay",
            dependencies: [
                "MossNostrKit",
                .product(
                    name: "Logger",
                    package: "logger-ios",
                    condition: .when(platforms: [.iOS])
                )
            ]
        ),
        .testTarget(
            name: "MossNostrKitTests",
            dependencies: ["MossNostrKit"]
        ),
        .testTarget(
            name: "MossNostrKitRelayTests",
            dependencies: ["MossNostrKitRelay"]
        )
    ]
)
