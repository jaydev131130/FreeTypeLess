import AppKit
import Carbon.HIToolbox
import DictationCore

/// 클립보드에 쓰고 ⌘V를 보낸 뒤, 잠시 후 원래 클립보드로 되돌린다.
public final class PasteInserter: TextInserting {
    /// 되돌리기를 기다리는 중인 작업과, 사용자의 원래 클립보드.
    private struct PendingRestore {
        let id: Int
        let task: Task<Void, Never>
        let snapshot: PasteboardSnapshot?
    }

    private let permissions: PermissionProviding
    private let frontApp: FrontAppProviding
    private var pending: PendingRestore?
    private var nextID = 0

    public init(permissions: PermissionProviding, frontApp: FrontAppProviding) {
        self.permissions = permissions
        self.frontApp = frontApp
    }

    public func insert(_ request: InsertionRequest) async -> InsertionOutcome {
        let text = request.appendTrailingSpace && !request.text.isEmpty ? request.text + " " : request.text
        let outcome = InsertionPolicy.decide(
            text: request.text,
            accessibility: permissions.accessibility,
            expectedApp: request.expectedApp,
            currentApp: frontApp.current(),
            secureInputActive: IsSecureEventInputEnabled())
        switch outcome {
        case .nothing: break
        case .copiedOnly: copyOnly(text)
        case .pasted: await paste(text)
        }
        Log.notice("글 넣기 결과: \(String(describing: outcome)) (\(text.count)자)")
        return outcome
    }

    public func copyOnly(_ text: String) {
        pending?.task.cancel()
        pending = nil
        PasteboardWriter.write(text)
    }

    private func paste(_ text: String) async {
        let pasteboard = NSPasteboard.general
        // 되돌리기가 남아 있으면 그 원본을 이어받는다 (앞선 받아쓰기 글을 "원본"으로 저장하지 않으려고).
        let snapshot = pending.map { $0.snapshot } ?? PasteboardSnapshot(of: pasteboard)
        pending?.task.cancel()
        let countAfterWrite = PasteboardWriter.write(text, to: pasteboard)
        await PasteKeystroke.waitForModifiersUp()
        PasteKeystroke.post()
        scheduleRestore(snapshot: snapshot, countAfterWrite: countAfterWrite)
    }

    private func scheduleRestore(snapshot: PasteboardSnapshot?, countAfterWrite: Int) {
        nextID += 1
        let id = nextID
        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Limits.clipboardRestoreSeconds * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.finishRestore(id: id, snapshot: snapshot, countAfterWrite: countAfterWrite)
        }
        pending = PendingRestore(id: id, task: task, snapshot: snapshot)
    }

    private func finishRestore(id: Int, snapshot: PasteboardSnapshot?, countAfterWrite: Int) {
        guard pending?.id == id else { return }
        pending = nil
        let pasteboard = NSPasteboard.general
        let shouldRestore = InsertionPolicy.shouldRestoreClipboard(
            outcome: .pasted, changeCountAfterWrite: countAfterWrite, currentChangeCount: pasteboard.changeCount)
        if shouldRestore { snapshot?.restore(to: pasteboard) }
    }
}
