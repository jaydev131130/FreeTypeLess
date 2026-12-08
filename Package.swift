// swift-tools-version: 6.2
import PackageDescription

// Nano 지원은 2026-12-07 main에 들어갔고 아직 태그된 릴리스가 없어 커밋 해시로 고정한다.
// traits: [] 는 음성 합성·화자 분리 기능을 빼고 받아쓰기만 빌드한다 (리소스 묶음 의존 제거).
let fluidAudio: Target.Dependency = .product(name: "FluidAudio", package: "FluidAudio")

let package = Package(
    name: "Badasseugi",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", revision: "5ce73147", traits: []),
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
