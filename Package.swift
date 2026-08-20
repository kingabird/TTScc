// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TTScc",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TTScc", targets: ["TTScc"])
    ],
    targets: [
        .executableTarget(
            name: "TTScc",
            path: "Sources/TTScc"
        ),
        .testTarget(
            name: "TTSccTests",
            dependencies: ["TTScc"],
            path: "Tests/TTSccTests"
        )
    ]
)
