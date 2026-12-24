//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import SwiftUI

struct TabModel: Identifiable {
    var id: NotchViews { view }
    let label: String
    let icon: String
    let view: NotchViews
}

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @ObservedObject var hiddenMenuBar = HiddenMenuBarItemsManager.shared
    @Namespace var animation
    /// 鼠标停在哪个标签按钮上；没停在任何一个上 → nil。
    @State private var hovered: NotchViews?

    /// 显示哪几个标签：Home 一直有；Shelf 在设置里打开了暂存器时有；「菜单栏」在 HiddenMenuBarItemsManager.showsTab 是 true 时有。
    var tabs: [TabModel] {
        var result = [TabModel(label: String(localized: "Home"), icon: "house.fill", view: .home)]
        if Defaults[.boringShelf] { result.append(TabModel(label: String(localized: "Shelf"), icon: "tray.fill", view: .shelf)) }
        if hiddenMenuBar.showsTab(currentView: coordinator.currentView) {
            result.append(TabModel(label: String(localized: "Menu Bar"), icon: "menubar.rectangle", view: .menuBar))
        }
        return result
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                    TabButton(label: tab.label, icon: tab.icon, selected: coordinator.currentView == tab.view) {
                        withAnimation(Motion.content) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 26)
                    .onHover { inside in
                        if inside { hovered = tab.view } else if hovered == tab.view { hovered = nil }
                    }
                    .foregroundStyle(tab.view == coordinator.currentView ? .white : .gray)
                    .background {
                        if tab.view == coordinator.currentView {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                        } else {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                                .hidden()
                        }
                    }
            }
        }
        .clipShape(Capsule())
        // 鼠标停着的那个标签按钮，正下方显示它的名字。盖在下面的内容上，不占位置，旁边的按钮不会被挤开。
        // （刘海的窗口不会变成当前窗口，系统的悬停提示在这里出不来，所以自己显示）
        .overlay(alignment: .topLeading) {
            if let index = tabs.firstIndex(where: { $0.view == hovered }) {
                Text(verbatim: tabs[index].label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(.black))
                    .frame(width: TabButton.width)
                    .offset(x: TabButton.width * CGFloat(index), y: 27)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: hovered)
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
