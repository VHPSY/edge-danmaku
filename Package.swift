// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "EdgeDanmakuApp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "EdgeDanmakuApp", targets: ["EdgeDanmakuApp"])
    ],
    targets: [
        .executableTarget(
            name: "EdgeDanmakuApp",
            path: "App",
            exclude: [
                "Windowing/EdgePanelSpike.swift",
                "Windowing/WindowObservationSpike.swift"
            ]
        ),
        .testTarget(
            name: "EdgeDanmakuAppTests",
            dependencies: ["EdgeDanmakuApp"],
            path: "Tests",
            sources: ["WindowingTests", "TextPipelineTests", "PlaybackTests", "ShellTests"]
        )
    ]
)
