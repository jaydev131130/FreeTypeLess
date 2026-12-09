// swift-tools-version: 6.0
import PackageDescription

// 대상 목록을 Package@swift-6.2.swift 와 같게 유지할 것.
// 초기 Swift 6.0 도구에는 .swiftLanguageMode 가 없어 컴파일러 옵션으로 지정한다.
let swift5Mode: [SwiftSetting] = [.unsafeFlags(["-swift-version", "5"])]

let fluidAudio: Target.Dependency = .product(name: "FluidAudio", package: "FluidAudio")

let package = Package(
    name: "Badasseugi",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", revision: "5ce731476a5e815c42635ea79e58bf37642fcb5c"),
    ],
    targets: [
        .target(name: "DictationCore", swiftSettings: swift5Mode),
        .target(
            name: "DictationEngine",
            dependencies: ["DictationCore", fluidAudio],
            swiftSettings: swift5Mode
        ),
        .target(
            name: "DictationMac",
            dependencies: ["DictationCore", fluidAudio],
            swiftSettings: swift5Mode
        ),
        .executableTarget(
            name: "Badasseugi",
            dependencies: ["DictationCore", "DictationEngine", "DictationMac"],
            swiftSettings: swift5Mode
        ),
        .executableTarget(name: "DictateCLI", dependencies: ["DictationCore", "DictationEngine"], swiftSettings: swift5Mode),
        .executableTarget(name: "CoreChecks", dependencies: ["DictationCore"], swiftSettings: swift5Mode),
    ]
)
