import DictationCore

// DictationCore에 없는 화면 문구. 뷰에 직접 쓰지 않고 여기서만 쓴다.
enum UIText {
    // 메뉴
    static let recordingStatus = "녹음 중"
    static let transcribingStatus = "변환 중"
    static let recentMenu = "최근 받아쓰기"
    static let editMenu = "편집"
    static let editUndo = "실행 취소"
    static let editCut = "오려두기"
    static let editCopy = "복사하기"
    static let editPaste = "붙여넣기"
    static let editSelectAll = "전체 선택"
    static let recentEmpty = "없음"
    static let settingsMenu = "설정"
    static let hotkeyGroup = "단축키"
    static let triggerGroup = "방식"
    static let languageGroup = "언어"
    static let styleGroup = "문체"
    static let appendSpace = "끝에 공백 붙이기"
    static let sounds = "효과음"
    static let openReplacements = "단어 교정표 열기"
    static let openGuide = "설정 및 안내…"
    static let quit = "종료"
    static let openAccessibilitySettings = "손쉬운 사용 설정 열기"
    static let openMicrophoneSettings = "마이크 설정 열기"
    static let hotkeyFailed = "단축키를 등록하지 못했습니다"
    static let hotkeyNeedsAccessibility = "이 단축키는 손쉬운 사용 권한이 필요합니다"
    static let accessibilityMissing = "손쉬운 사용 권한이 없어 자동 붙여넣기가 꺼져 있습니다"
    static let microphoneDenied = "마이크 권한이 꺼져 있습니다"
    static let globeKeyWarning = "🌐 키 설정을 바꿔야 Fn이 제대로 동작합니다"
    static let openKeyboardSettings = "키보드 설정 열기"

    // 안내 창
    static let windowTitle = "FreeTypeLess 설정 및 안내"
    static let refresh = "새로 고침"
    static let currentHotkey = "현재 단축키"
    static let stepMicrophone = "1. 마이크 권한"
    static let stepModel = "2. 음성 모델"
    static let stepAccessibility = "3. 손쉬운 사용 권한"
    static let stepGlobeKey = "4. 🌐 키 설정"
    static let stepTest = "5. 시험 받아쓰기"
    static let requestMicrophone = "권한 요청"
    static let openSettings = "설정 열기"
    static let retry = "다시 시도"
    static let promptAccessibility = "권한 요청"
    static let accessibilityExplain = "자동 붙여넣기와 Fn 같은 단독 키 단축키에 필요합니다. 건너뛰면 복사만 되고 ⌘V로 붙여넣어야 합니다."
    static let rebuildNote = "앱을 다시 빌드하거나 교체하면 목록에 켜져 있어도 동작하지 않을 수 있습니다. 목록에서 지우고 다시 추가하세요 (또는 터미널에서 tccutil reset Accessibility local.badasseugi)."
    static let globeKeyDone = "🌐 키가 “아무것도 안 함”으로 설정되어 있습니다"
    static let testHint = "아래 칸을 클릭한 뒤, 단축키를 누른 채 말해 보세요."
    static let granted = "허용됨"
    static let notGranted = "허용 안 됨"
    static let limitsTitle = "Typeless와 다른 점"
    static let limits = [
        "AI가 글을 다듬어 다시 쓰지 않습니다 (군말 제거만 합니다)",
        "지원 언어는 한국어와 영어 중심이며 100개 이상의 언어는 지원하지 않습니다",
        "말하는 동안 글이 실시간으로 나타나지 않고, 말을 마친 뒤 한 번에 넣습니다",
    ]
}
