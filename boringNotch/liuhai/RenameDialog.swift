//
//  RenameDialog.swift
//  LiuHai
//
//  给暂存器里的文件改名：一个小窗口，里面是名字输入框、「重新命名」和「取消」。
//

import AppKit

@MainActor
enum RenameDialog {
    /// 打开窗口，等用户填好新名字。返回新的文件名；用户点了取消 → nil。
    ///   新名字没写扩展名，原来的有 → 补上原来的扩展名（photo.png 改成 ab → ab.png）
    ///   新名字里有 / → 换成 :（和访达一样，文件名里存的是 :，访达显示成 /）
    static func ask(name: String) -> String? {
        let alert = NSAlert()
        alert.messageText = String(localized: "Rename")
        alert.addButton(withTitle: String(localized: "Rename"))
        alert.addButton(withTitle: String(localized: "Cancel"))

        let field = FileNameField(string: name)
        field.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        // 名字是空的、或者没有改过 → 「重新命名」是灰的
        let button = alert.buttons[0]
        let check = { button.isEnabled = !field.stringValue.trimmingCharacters(in: .whitespaces).isEmpty && field.stringValue != name }
        let watcher = TextFieldWatcher(onChange: check)
        field.delegate = watcher
        check()

        let response = withExtendedLifetime(watcher) { NotchDialog.run(alert) }
        guard response == .alertFirstButtonReturn else { return nil }

        var new = field.stringValue.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: ":")
        let ext = (name as NSString).pathExtension
        if (new as NSString).pathExtension.isEmpty && !ext.isEmpty { new += "." + ext }
        return new
    }
}

/// 文件名输入框：光标进来时，只选中扩展名前面的部分，直接打字就能换掉（和访达一样）。
private final class FileNameField: NSTextField {
    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        // 系统接着会把整个名字选中，等它选完再改
        RunLoop.main.perform(inModes: [.modalPanel]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                let base = (self.stringValue as NSString).deletingPathExtension
                self.currentEditor()?.selectedRange = NSRange(location: 0, length: (base as NSString).length)
            }
        }
        return became
    }
}

/// 输入框里的字每改一次，就调用一次 onChange。
@MainActor
final class TextFieldWatcher: NSObject, NSTextFieldDelegate {
    private let onChange: () -> Void
    init(onChange: @escaping () -> Void) { self.onChange = onChange }
    func controlTextDidChange(_ notification: Notification) { onChange() }
}
