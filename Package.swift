// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LocalDictate",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LocalDictate", targets: ["LocalDictate"])
    ],
    dependencies: [
        // Whisper.cpp Swift bindings for local speech recognition
        .package(url: "https://github.com/ggerganov/whisper.cpp.git", branch: "master"),
        // Local LLM for text correction
        .package(url: "https://github.com/ggerganov/llama.cpp.git", branch: "master"),
    ],
    targets: [
        .executableTarget(
            name: "LocalDictate",
            dependencies: [],
            path: "Sources",
            resources: [
                .copy("Resources")
            ]
        )
    ]
)
