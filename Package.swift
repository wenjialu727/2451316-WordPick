// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WordPick",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "WordPickCore", targets: ["WordPickCore"]),
        .library(name: "WordPickVision", targets: ["WordPickVision"]),
        .executable(name: "WordPickDatasetEvaluator", targets: ["WordPickDatasetEvaluator"])
    ],
    targets: [
        .target(
            name: "WordPickCore",
            path: "Sources/WordPickCore",
            resources: [.process("Resources/Vocab")]
        ),
        .target(
            name: "WordPickVision",
            dependencies: ["WordPickCore"],
            path: "Sources/WordPickVision"
        ),
        .executableTarget(
            name: "WordPickDatasetEvaluator",
            dependencies: ["WordPickCore", "WordPickVision"],
            path: "Sources/WordPickDatasetEvaluator"
        ),
        .testTarget(
            name: "WordPickCoreTests",
            dependencies: ["WordPickCore"],
            path: "Tests/WordPickCoreTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "WordPickVisionTests",
            dependencies: ["WordPickVision"],
            path: "Tests/WordPickVisionTests"
        )
    ]
)
