import Foundation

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

@MainActor func waitUntil(timeout: Double = 3, _ condition: () -> Bool) async -> Bool {
    let pollNanoseconds: UInt64 = 10_000_000
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        if Date() > deadline { return false }
        try? await Task.sleep(nanoseconds: pollNanoseconds)
    }
    return true
}
