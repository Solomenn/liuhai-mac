//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import SwiftUI

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @ObservedObject var hiddenMenuBar = HiddenMenuBarItemsManager.shared
    @Namespace var animation

    /// 显示哪几个标签：Home 一直有；Shelf 在设置里打开了文件架时有；「菜单栏」在 HiddenMenuBarItemsManager.showsTab 是 true 时有。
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
                        withAnimation(.smooth) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 26)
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
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
