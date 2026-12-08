import Combine
import DictationCore
import Foundation

/// HUD 화면이 그리는 값.
@MainActor final class HUDModel: ObservableObject {
    @Published private(set) var content: HUDContent = .done
    @Published private(set) var level: Float = 0
    @Published private(set) var recordingStartedAt = Date()

    func update(content next: HUDContent, now: Date = Date()) {
        if next == .recording { recordingStartedAt = now }
        level = 0
        content = next
    }

    func update(level next: Float) {
        guard content == .recording else { return }
        level = min(max(next, 0), 1)
    }
}
