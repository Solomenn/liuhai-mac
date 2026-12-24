//
//  NotchDialog.swift
//  LiuHai
//
//  从展开的刘海里打开的窗口（选文件、改名、转换图片、出错提示）都从这里打开：
//    先把刘海收起来（刘海永远显示在最前面，不收起就会挡住窗口）→ 把程序切到前台（这样按 Esc 能取消）→ 打开窗口
//    → 窗口关掉以后，把程序切回后台。
//

import AppKit

extension Notification.Name {
    /// NotchDialog 要打开窗口时发出，每个 ContentView 收到就把自己的刘海收起来。
    static let closeNotchForDialog = Notification.Name("closeNotchForDialog")
    /// NotchDialog.showInShelf 发出，收着的刘海收到就展开。
    static let openNotchForShelf = Notification.Name("openNotchForShelf")
}

@MainActor
enum NotchDialog {
    /// 打开选文件或存文件的窗口（NSOpenPanel 是 NSSavePanel 的一种），用户点完按钮后把结果传给 done。
    static func begin(_ panel: NSSavePanel, done: @escaping @MainActor (NSApplication.ModalResponse) -> Void) {
        prepare()
        panel.begin { response in
            MainActor.assumeIsolated {
                finish()
                done(response)
            }
        }
    }

    /// 打开提示窗口，等用户点完按钮，返回点的是哪个按钮。
    static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        prepare()
        defer { finish() }
        return alert.runModal()
    }

    /// 收起刘海。打开了别的程序的窗口（文件、日历、访达）时调用，刘海不挡在它上面。
    static func closeNotch() {
        NotificationCenter.default.post(name: .closeNotchForDialog, object: nil)
    }

    /// 让用户看到做成了：把 item 放进暂存器（已经在里面 → 不重复放）并选中，刘海展开到暂存器。
    /// 用在压缩、转换图片、去掉背景、生成 PDF 做好新文件以后，和给文件改名以后。
    static func showInShelf(_ item: ShelfItem) {
        ShelfStateViewModel.shared.add([item])
        ShelfSelectionModel.shared.selectSingle(item)
        // 点完右键菜单时鼠标常常已经不在刘海上，刘海会在 0.1 秒后收起。等 0.3 秒：收起了 → 重新展开；没收起 → 本来就开着
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            BoringViewCoordinator.shared.currentView = .shelf
            NotificationCenter.default.post(name: .openNotchForShelf, object: nil)
            try? await Task.sleep(for: .milliseconds(400))   // 等刘海展开好，再滚到这个文件
            ShelfSelectionModel.shared.scrollTarget = item.id
        }
    }

    static func prepare() {
        closeNotch()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 设置窗口还开着 → 程序留在前台；没开着 → 切回后台（程序坞里的图标消失）。
    static func finish() {
        if SettingsWindowController.shared.window?.isVisible == true { return }
        NSApp.setActivationPolicy(.accessory)
        NSApp.deactivate()
    }
}
