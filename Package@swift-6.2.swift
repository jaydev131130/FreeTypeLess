// swift-tools-version: 6.2
import PackageDescription

// 대상 목록을 Package.swift 와 같게 유지할 것.
let fluidAudio: Target.Dependency = .product(name: "FluidAudio", package: "FluidAudio")

let package = Package(
    name: "Badasseugi",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", revision: "5ce731476a5e815c42635ea79e58bf37642fcb5c", traits: []),
    ],
    targets: [
        .target(name: "DictationCore"),
        .target(
            name: "DictationEngine",
            dependencies: ["DictationCore", fluidAudio],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "DictationMac",
            dependencies: ["DictationCore", fluidAudio],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Badasseugi",
            dependencies: ["DictationCore", "DictationEngine", "DictationMac"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(name: "DictateCLI", dependencies: ["DictationCore", "DictationEngine"]),
        .executableTarget(name: "CoreChecks", dependencies: ["DictationCore"]),
    ]
)
