import DictationCore

/// 화면 아래 표시. 조정자는 이 프로토콜만 안다 (자체 점검에서는 기록용 가짜를 쓴다).
@MainActor protocol HUDPresenting: AnyObject {
    /// hideAfter: nil이면 다음 표시까지 유지, 0이면 즉시 숨김.
    func show(_ content: HUDContent, hideAfter: Double?)
    /// 입력 크기 0...1.
    func updateLevel(_ level: Float)
}
