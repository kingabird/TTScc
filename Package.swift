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
            dependencies: ["TTSccBackendResources"],
            path: "Sources/TTScc"
        ),
        .target(
            name: "TTSccBackendResources",
            path: "backend",
            sources: ["BackendResources.swift"],
            resources: [.copy("ttscc_backend.py"), .copy("ttscc_indextts_adapter.py")]
        ),
        .testTarget(
            name: "TTSccTests",
            dependencies: ["TTScc"],
            path: "Tests/TTSccTests"
        )
    ]
)
