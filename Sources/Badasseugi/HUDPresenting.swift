import DictationCore

@MainActor protocol HUDPresenting: AnyObject {
    func show(_ content: HUDContent, hideAfter: Double?)
    func updateLevel(_ level: Float)
}
