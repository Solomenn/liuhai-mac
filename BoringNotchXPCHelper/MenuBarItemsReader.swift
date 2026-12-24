//
//  MenuBarItemsReader.swift
//  BoringNotchXPCHelper
//
//  读菜单栏图标、按下菜单栏图标。主程序在沙盒里，不能用辅助功能读别的程序，所以这两件事放在这个助手（不在沙盒里）里做。
//  读法和 Solomenn/mac-menubar-icons 的 Sources/MenuBarIcons.swift 里 AX.icons(of:) 一样：
//    每个正在运行的程序 → 读它的 AXExtrasMenuBar（程序在菜单栏右侧的那一排图标）→ 每个子元素是一个图标。
//

import AppKit
import ApplicationServices

extension BoringNotchXPCHelper {

    /// 主程序调用：读出所有程序的菜单栏图标，用 JSON 交回。
    /// 交回的是一个数组，每个图标一项：pid（程序的进程号）、index（这个图标在该程序所有菜单栏图标里排第几个，从 0 开始）、
    ///   bundle（程序的 bundle id）、label（辅助功能给的说明文字，可能是空的）、x、y、width、height（图标在屏幕上的位置，左上角为原点）。
    /// 没有辅助功能权限 → 交回 nil。
    @objc func menuBarItems(with reply: @escaping (Data?) -> Void) {
        guard AXIsProcessTrusted() else {
            reply(nil)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            var result: [[String: Any]] = []
            for app in NSWorkspace.shared.runningApplications {
                guard let bundle = app.bundleIdentifier else { continue }
                for (index, child) in Self.menuBarChildren(of: app.processIdentifier).enumerated() {
                    let frame = Self.frame(of: child)
                    result.append([
                        "pid": Int(app.processIdentifier),
                        "index": index,
                        "bundle": bundle,
                        "label": Self.label(of: child),
                        "x": frame.minX, "y": frame.minY, "width": frame.width, "height": frame.height,
                    ])
                }
            }
            reply(try? JSONSerialization.data(withJSONObject: result))
        }
    }

    /// 主程序调用：按下进程号为 pid 的程序的第 index 个菜单栏图标（和用鼠标点它一样，它的菜单会弹出来）。
    /// 按下了 → 交回 true；没有权限、找不到这个图标 → 交回 false。
    /// 菜单弹出后，那个程序要跟着鼠标走菜单，常常来不及回话，按下的结果会是“等回话超时”（-25204），菜单其实已经开了，所以这种情况也算按下了。
    @objc func pressMenuBarItem(_ pid: Int32, index: Int, with reply: @escaping (Bool) -> Void) {
        guard AXIsProcessTrusted() else {
            reply(false)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let children = Self.menuBarChildren(of: pid)
            guard index >= 0, index < children.count else {
                reply(false)
                return
            }
            let element = children[index]
            AXUIElementSetMessagingTimeout(element, 0.5)
            let result = AXUIElementPerformAction(element, kAXPressAction as CFString)
            reply(result == .success || result == .cannotComplete)
        }
    }

    /// 进程号为 pid 的程序在菜单栏上的图标。这个程序没有菜单栏图标，或者 0.15 秒内没回应 → 返回空数组。
    private static func menuBarChildren(of pid: pid_t) -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        guard let bar = attribute(app, "AXExtrasMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
        return attribute(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    /// 图标的说明文字：依次取 AXDescription、AXTitle、AXHelp，取到第一个不是空的就用它；都是空的 → 空字符串。
    private static func label(of element: AXUIElement) -> String {
        for name in [kAXDescriptionAttribute, kAXTitleAttribute, kAXHelpAttribute] {
            if let text = attribute(element, name) as? String, !text.isEmpty { return text }
        }
        return ""
    }

    /// 图标在屏幕上的位置和大小（左上角为原点，和辅助功能的坐标一样）。读不到 → 位置 (0, 0)、大小 0。
    private static func frame(of element: AXUIElement) -> CGRect {
        var point = CGPoint.zero
        var size = CGSize.zero
        if let value = attribute(element, kAXPositionAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
            AXValueGetValue(value as! AXValue, .cgPoint, &point)
        }
        if let value = attribute(element, kAXSizeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
            AXValueGetValue(value as! AXValue, .cgSize, &size)
        }
        return CGRect(origin: point, size: size)
    }
}
