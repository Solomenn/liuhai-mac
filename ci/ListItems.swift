// 测试用：用辅助功能列出测试程序（bundle id 以 com.solomenn.liuhai.test. 开头）的菜单栏图标，每行：程序名 x y 宽 高（左上角为原点）
// （macOS 26 上菜单栏图标的窗口都归 Control Center，用窗口列表分不出是哪个程序的，所以用辅助功能读）
import AppKit

for app in NSWorkspace.shared.runningApplications where app.bundleIdentifier?.hasPrefix("com.solomenn.liuhai.test.") == true {
    let ax = AXUIElementCreateApplication(app.processIdentifier)
    var bar: CFTypeRef?
    guard AXUIElementCopyAttributeValue(ax, "AXExtrasMenuBar" as CFString, &bar) == .success else { continue }
    var children: CFTypeRef?
    AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &children)
    for child in children as? [AXUIElement] ?? [] {
        var p = CGPoint.zero, s = CGSize.zero
        var v: CFTypeRef?
        if AXUIElementCopyAttributeValue(child, kAXPositionAttribute as CFString, &v) == .success { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
        if AXUIElementCopyAttributeValue(child, kAXSizeAttribute as CFString, &v) == .success { AXValueGetValue(v as! AXValue, .cgSize, &s) }
        print(app.localizedName ?? "?", Int(p.x), Int(p.y), Int(s.width), Int(s.height))
    }
}
print("ax trusted:", AXIsProcessTrusted())
