//
//  HiddenMenuBarItems.swift
//  LiuHai
//
//  被刘海挡住的菜单栏图标：刘海展开后，「菜单栏」标签页把这些图标列出来，点一下就打开它的菜单。
//  按时间顺序：
//    1. HiddenMenuBarItemsManager 每 3 秒让 XPC 助手读一次所有程序的菜单栏图标和位置（助手不在沙盒里，见 BoringNotchXPCHelper/MenuBarItemsReader.swift）
//    2. isHidden 按位置挑出被刘海挡住的图标，放进 items
//    3. showsTab 是 true（有被挡住的图标、或者没有辅助功能权限、或者你正在看这个标签）→ BoringHeader 显示标签按钮，里面多一个「菜单栏」标签
//    4. 用户点「菜单栏」标签里的一个图标 → 刘海收起 → 0.35 秒后助手按下这个图标 → 它的菜单弹出来
//

import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

/// 助手交回的一个菜单栏图标。字段的意思见 BoringNotchXPCHelper/MenuBarItemsReader.swift 的 menuBarItems(with:)。
struct MenuBarItemInfo: Codable, Identifiable, Equatable {
    let pid: Int32
    let index: Int
    let bundle: String
    let label: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    var id: String { "\(pid)-\(index)" }
    var frame: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

@MainActor
final class HiddenMenuBarItemsManager: ObservableObject {
    static let shared = HiddenMenuBarItemsManager()

    /// 被刘海挡住的图标，按在菜单栏上从左到右的顺序排。
    @Published private(set) var items: [MenuBarItemInfo] = []
    /// 助手有没有辅助功能权限。最近一次读图标时助手交回 nil → false。
    @Published private(set) var authorized = true

    /// 要不要显示「菜单栏」标签（currentView 是刘海现在显示的标签）：
    ///   有被刘海挡住的图标 → 显示
    ///   没有辅助功能权限 → 显示（标签里是打开权限的按钮，不然你不知道这个功能为什么没用）
    ///   正在看这个标签 → 显示（图标刚好全没了时，标签按钮不会在你眼前消失）
    ///   其他 → 不显示
    func showsTab(currentView: NotchViews) -> Bool {
        !items.isEmpty || !authorized || currentView == .menuBar
    }

    private var timer: Timer?
    private var reading = false

    private init() {
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        Task { await refresh() }
    }

    /// 让助手读一次所有菜单栏图标，挑出被刘海挡住的，更新 items。上一次还没读完时不重复读。
    func refresh() async {
        guard !reading else { return }
        reading = true
        defer { reading = false }
        guard let data = await XPCHelperClient.shared.menuBarItems(),
              let all = try? JSONDecoder().decode([MenuBarItemInfo].self, from: data) else {
            authorized = false
            items = []
            return
        }
        authorized = true
        let hidden = all.filter { Self.isHidden($0.frame) }.sorted { $0.x < $1.x }
        if hidden != items { items = hidden }
    }

    /// 一个图标是不是被刘海挡住了（frame 是图标的位置，左上角为原点）：
    ///   宽或高是 0 → 不算（这是被系统或 MenuBarIcons 这类工具故意藏起来的，按下去也打不开）
    ///   图标中心不在任何屏幕上 → 算（被挤出了菜单栏）
    ///   图标在带刘海的屏幕上、左边缘在刘海右侧那块菜单栏的左边 → 算（被刘海挡住，或者被挤到刘海左边看不见了）
    ///   其他 → 不算
    /// 测试用：启动时带环境变量 LIUHAI_FAKE_NOTCH_RIGHT_X=数字 → 把主屏幕当成刘海屏，刘海右边缘在这个 x 坐标
    static func isHidden(_ frame: CGRect) -> Bool {
        guard frame.width > 0, frame.height > 0, let primary = NSScreen.screens.first else { return false }
        let fakeRightX = ProcessInfo.processInfo.environment["LIUHAI_FAKE_NOTCH_RIGHT_X"].flatMap(Double.init)
        for screen in NSScreen.screens {
            let sf = screen.frame
            // 屏幕位置换成左上角为原点的坐标，和图标的坐标一致
            let axRect = CGRect(x: sf.minX, y: primary.frame.height - sf.maxY, width: sf.width, height: sf.height)
            guard axRect.contains(CGPoint(x: frame.midX, y: frame.midY)) else { continue }
            if let right = screen.auxiliaryTopRightArea, frame.minX < right.minX { return true }
            if let fakeRightX, screen == primary, frame.minX < fakeRightX { return true }
            return false
        }
        return true
    }

    /// 打开一个被挡住的图标的菜单：先收起刘海（不然刘海会盖住弹出来的菜单），0.35 秒后让助手按下这个图标。
    func open(_ item: MenuBarItemInfo, closing vm: BoringViewModel) {
        vm.close()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            _ = await XPCHelperClient.shared.pressMenuBarItem(pid: item.pid, index: item.index)
        }
    }

    /// 图标对应程序的程序图标；找不到这个程序 → 通用的程序图标。
    static func appIcon(for item: MenuBarItemInfo) -> NSImage {
        NSRunningApplication(processIdentifier: item.pid)?.icon ?? NSWorkspace.shared.icon(for: .application)
    }

    /// 鼠标停在图标上时显示的文字：「程序名：说明文字」，没有说明文字 → 只显示程序名。
    static func tooltip(for item: MenuBarItemInfo) -> String {
        let name = appName(for: item)
        return item.label.isEmpty ? name : "\(name)：\(item.label)"
    }

    /// 图标下面那行小字：
    ///   刘海自己的图标 → 程序名（它的说明文字是图标的名字 sparkle，看不懂）
    ///   有说明文字（例如 Control Center 的 Wi-Fi、电池）→ 说明文字
    ///   没有说明文字 → 程序名
    /// 同一个程序的好几个图标、Control Center 管的所有系统图标，程序图标都一样，靠这行小字分开。
    static func caption(for item: MenuBarItemInfo) -> String {
        if item.pid == ProcessInfo.processInfo.processIdentifier || item.label.isEmpty { return appName(for: item) }
        return item.label
    }

    private static func appName(for item: MenuBarItemInfo) -> String {
        NSRunningApplication(processIdentifier: item.pid)?.localizedName ?? item.bundle
    }
}

/// 刘海展开后「菜单栏」标签页的内容：
///   没有辅助功能权限 → 一句说明和一个打开权限的按钮
///   没有被挡住的图标 → 对勾图标和一句说明
///   其他 → 被挡住的图标排成几行，每格上面是所属程序的程序图标，下面一行小字是图标的说明文字（没有说明文字就是程序名）
struct HiddenMenuBarItemsView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var manager = HiddenMenuBarItemsManager.shared

    var body: some View {
        Group {
            if !manager.authorized {
                VStack(spacing: 10) {
                    Text("LiuHai needs Accessibility access to read menu bar icons hidden by the notch.")
                        .foregroundStyle(.gray)
                    Button {
                        XPCHelperClient.shared.requestAccessibilityAuthorization()
                    } label: {
                        Label("Open Accessibility Settings", systemImage: "lock.open")
                    }
                    .buttonStyle(.bordered)
                }
            } else if manager.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.circle")
                        .font(.largeTitle)
                    Text("No menu bar icons are hidden by the notch")
                }
                .foregroundStyle(.gray)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 6)], spacing: 8) {
                        ForEach(manager.items) { item in
                            Button {
                                manager.open(item, closing: vm)
                            } label: {
                                VStack(spacing: 3) {
                                    Image(nsImage: HiddenMenuBarItemsManager.appIcon(for: item))
                                        .resizable()
                                        .frame(width: 32, height: 32)
                                    Text(HiddenMenuBarItemsManager.caption(for: item))
                                        .font(.system(size: 10))
                                        .foregroundStyle(.gray)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                                .frame(width: 68)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(HiddenMenuBarItemsManager.tooltip(for: item))
                        }
                    }
                    .padding(.top, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
