import AppKit
import Carbon.HIToolbox
import DictationCore

public final class PasteInserter: TextInserting {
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
        let outcome = decide(request)
        let final = await perform(outcome, text: text, request: request)
        Log.notice("글 넣기 결과: \(String(describing: final)) (\(text.count)자)")
        return final
    }

    private func decide(_ request: InsertionRequest) -> InsertionOutcome {
        InsertionPolicy.decide(
            text: request.text,
            accessibility: permissions.accessibility,
            expectedApp: request.expectedApp,
            currentApp: frontApp.current(),
            secureInputActive: IsSecureEventInputEnabled())
    }

    private func perform(_ outcome: InsertionOutcome, text: String, request: InsertionRequest) async -> InsertionOutcome {
        switch outcome {
        case .nothing:
            return outcome
        case .copiedOnly:
            copyOnly(text)
            return outcome
        case .pasted:
            await PasteKeystroke.waitForModifiersUp()
            let recheck = decide(request)
            guard recheck == .pasted else {
                copyOnly(text)
                return recheck
            }
            paste(text)
            return outcome
        }
    }

    public func copyOnly(_ text: String) {
        pending?.task.cancel()
        pending = nil
        PasteboardWriter.write(text)
    }

    private func paste(_ text: String) {
        let pasteboard = NSPasteboard.general
        let snapshot = pending.map { $0.snapshot } ?? PasteboardSnapshot(of: pasteboard)
        pending?.task.cancel()
        let countAfterWrite = PasteboardWriter.write(text, to: pasteboard)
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
        guard shouldRestore else { return }
        if let snapshot { snapshot.restore(to: pasteboard) } else { pasteboard.clearContents() }
    }
}
