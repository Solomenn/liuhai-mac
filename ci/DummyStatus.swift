// 测试用：一个只有菜单栏图标的程序（像微信、Dropbox 那样）。图标是一段文字，文字取自 Info.plist 的 CFBundleName（例如 DummyA）；
//   点开是一个有 Alpha、Beta 两项的菜单。改自 Solomenn/mac-menubar-icons 的 ci/DummyStatus.swift
import AppKit

@main
enum Main {
    static var item: NSStatusItem!
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Dummy"
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Alpha", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Beta", action: nil, keyEquivalent: ""))
        item.menu = menu
        app.run()
    }
}
