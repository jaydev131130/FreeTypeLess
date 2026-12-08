import Foundation

/// 테스트 프레임워크가 없어서 만든 작은 검사 도구. 출력은 자체 점검에서만 한다.
@MainActor final class CheckHarness {
    private(set) var total = 0
    private(set) var failures: [String] = []

    func check(_ name: String, _ condition: Bool) {
        total += 1
        guard !condition else { return }
        failures.append(name)
        print("FAIL: \(name)")
    }

    var summary: String {
        "selftest: \(total - failures.count)/\(total) checks passed" + (failures.isEmpty ? "" : ", \(failures.count) failed")
    }

    var passed: Bool { failures.isEmpty }
}

/// 조건이 참이 될 때까지 짧게 끊어 기다린다.
@MainActor func waitUntil(timeout: Double = 3, _ condition: () -> Bool) async -> Bool {
    let pollNanoseconds: UInt64 = 10_000_000
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        if Date() > deadline { return false }
        try? await Task.sleep(nanoseconds: pollNanoseconds)
    }
    return true
}
