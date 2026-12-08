// swift-tools-version: 6.0
import PackageDescription

// Swift 6.0~6.1용 설정. Swift 6.2 이상은 Package@swift-6.2.swift 를 쓴다 (두 파일의 대상 목록을 같게 유지할 것).
// 여기서는 패키지 trait를 쓸 수 없어 FluidAudio 전체(음성 합성·화자 분리 포함)를 빌드한다. 동작은 같고 빌드만 더 오래 걸린다.
// Nano 지원은 2026-12-07 main에 들어갔고 아직 태그된 릴리스가 없어 커밋 해시로 고정한다.
// 모든 대상을 Swift 5 언어 모드로 빌드한다 (구버전 컴파일러에서 가장 무난하다). `.swiftLanguageMode`는 초기 Swift 6.0 도구에 없어서
// 모든 6.x에서 통하는 컴파일러 옵션으로 지정한다.
let swift5Mode: [SwiftSetting] = [.unsafeFlags(["-swift-version", "5"])]

let fluidAudio: Target.Dependency = .product(name: "FluidAudio", package: "FluidAudio")

let package = Package(
    name: "Badasseugi",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", revision: "5ce73147"),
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
