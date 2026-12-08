import AppKit

/// 메뉴 막대에 보이지 않는 앱이라도 편집 메뉴가 있어야 창 안의 입력 칸에서 ⌘V·⌘C·⌘A가 동작한다.
/// 시험 받아쓰기 칸에 글이 들어가려면 이 메뉴가 필요하다.
@MainActor enum EditMenu {
    static func install() {
        let edit = NSMenu(title: UIText.editMenu)
        edit.addItem(withTitle: UIText.editUndo, action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(.separator())
        edit.addItem(withTitle: UIText.editCut, action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: UIText.editCopy, action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: UIText.editPaste, action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: UIText.editSelectAll, action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let editItem = NSMenuItem()
        editItem.submenu = edit
        let main = NSMenu()
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}
