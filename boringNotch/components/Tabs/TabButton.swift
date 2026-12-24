//
//  TabButton.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-24.
//

import SwiftUI

struct TabButton: View {
    let label: String
    let icon: String
    let selected: Bool
    let onClick: () -> Void
    
    /// 鼠标停在这个标签按钮上：图标右边显示标签名字。
    /// （刘海的窗口不会变成当前窗口，系统的悬停提示在这里出不来，所以自己显示）
    @State private var hovering = false

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                if hovering {
                    Text(label)
                        .font(.system(size: 11, weight: .medium))
                        .fixedSize()
                }
            }
            .padding(.horizontal, 15)
            .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering = $0 }
        .animation(.smooth(duration: 0.2), value: hovering)
    }
}

#Preview {
    TabButton(label: "Home", icon: "tray.fill", selected: true) {
        print("Tapped")
    }
}
