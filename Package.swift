// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TOActionSheet",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "TOActionSheet",
            targets: ["TOActionSheet"]
        )
    ],
    targets: [
        .target(
            name: "TOActionSheet",
            path: "TOActionSheet",
            resources: [.process("Resources")],
            publicHeadersPath: "include"
        ),
        .testTarget(
            name: "TOActionSheetTests",
            dependencies: ["TOActionSheet"],
            path: "Tests/TOActionSheetTests"
        )
    ]
)
