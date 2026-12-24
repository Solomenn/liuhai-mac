//
//  OnboardingView.swift
//  boringNotch
//
//  Created by Alexander on 2025-06-23.
//

import SwiftUI

// 辅助功能放在第一个：音量和亮度提示、菜单栏图标都要用它。
// 摄像头、日历、提醒事项不在这里问，因为镜子和日历默认都是关的：
//   第一次点刘海里的镜子按钮 → 问摄像头；在设置里打开「显示日历」→ 问日历和提醒事项
enum OnboardingStep {
    case welcome
    case accessibilityPermission
    case musicPermission
    case finished
}

struct OnboardingView: View {
    @State var step: OnboardingStep = .welcome
    let onFinish: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        ZStack {
            switch step {
            case .welcome:
                WelcomeView {
                    withAnimation(.easeInOut(duration: 0.6)) {
                        step = .accessibilityPermission
                    }
                }
                .transition(.opacity)

            case .accessibilityPermission:
                PermissionRequestView(
                    icon: Image(systemName: "hand.raised.fill"),
                    title: "Enable Accessibility Access",
                    description: "Accessibility access lets LiuHai replace the system volume and brightness HUDs, and read menu bar icons hidden by the notch so they can be shown in the notch.",
                    privacyNote: "Accessibility access is used only for these features. No data is collected or shared.",
                    onAllow: {
                        Task {
                            await requestAccessibilityPermission()
                            withAnimation(.easeInOut(duration: 0.6)) {
                                step = .musicPermission
                            }
                        }
                    },
                    onSkip: {
                        withAnimation(.easeInOut(duration: 0.6)) {
                            step = .musicPermission
                        }
                    }
                )
                .transition(.opacity)
                
            case .musicPermission:
                MusicControllerSelectionView(
                    onContinue: {
                        withAnimation(.easeInOut(duration: 0.6)) {
                            BoringViewCoordinator.shared.firstLaunch = false
                            step = .finished
                        }
                    }
                )
                .transition(.opacity)

            case .finished:
                OnboardingFinishView(onFinish: onFinish, onOpenSettings: onOpenSettings)
            }
        }
        .frame(width: 400, height: 600)
        .overlay(alignment: .top) { progressBar }
    }

    /// 欢迎页后面的三页，按出现的顺序。
    private static let pages: [OnboardingStep] = [.accessibilityPermission, .musicPermission, .finished]

    /// 窗口最上面一行：左边是返回按钮（回到上一页，第一页回到欢迎页），中间三个点表示一共三页、现在在第几页。欢迎页不显示。
    @ViewBuilder
    private var progressBar: some View {
        if let index = Self.pages.firstIndex(of: step) {
            HStack(spacing: 7) {
                ForEach(Self.pages.indices, id: \.self) { i in
                    Circle()
                        .fill(i == index ? Color.effectiveAccent : Color.secondary.opacity(0.35))
                        .frame(width: 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .overlay(alignment: .leading) {
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        step = index == 0 ? .welcome : Self.pages[index - 1]
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Back"))
                .padding(.leading, 12)
            }
        }
    }

    // MARK: - Permission Request Logic

    func requestAccessibilityPermission() async {
        await XPCHelperClient.shared.ensureAccessibilityAuthorization(promptIfNeeded: true)
    }
}
