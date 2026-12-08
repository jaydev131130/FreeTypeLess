// swift-tools-version: 6.2
import PackageDescription

// Swift 6.2 이상용 설정. 구버전은 Package.swift 를 쓴다 (두 파일의 대상 목록을 같게 유지할 것).
// Nano 지원은 2026-12-07 main에 들어갔고 아직 태그된 릴리스가 없어 커밋 해시로 고정한다.
// traits: [] 는 음성 합성·화자 분리 기능을 빼고 받아쓰기만 빌드한다.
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
