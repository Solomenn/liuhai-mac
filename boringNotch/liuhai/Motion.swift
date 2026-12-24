//
//  Motion.swift
//  LiuHai
//
//  刘海里所有动画的快慢和样子都写在这里，别的文件只写“用哪一个”。
//  系统设置里打开了「减弱动态效果」→ 不缩放、不移动、不模糊、不回弹，只淡入淡出。
//

import AppKit
import SwiftUI

@MainActor
enum Motion {
    /// 系统设置 → 辅助功能 →「减弱动态效果」打开了吗。
    static var isReduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private static func spring(_ response: Double, _ damping: Double) -> Animation {
        isReduced ? .easeOut(duration: 0.18) : .spring(response: response, dampingFraction: damping)
    }

    // MARK: 快慢（response 越小越快；damping 是 1 → 不回弹，越小回弹越明显）

    /// 刘海展开：快，到位时轻轻回弹一下。
    static var open: Animation { spring(0.42, 0.76) }
    /// 刘海收起：不回弹，直接收进去。
    static var close: Animation { spring(0.36, 0.95) }
    /// 刘海里的内容换掉：换标签页、换歌、换歌词、换下一个 agent 请求。
    static var content: Animation { spring(0.38, 0.86) }
    /// 跟着鼠标的小反应：停在上面、按下去、松开。
    static var touch: Animation { spring(0.26, 0.62) }

    // MARK: 出现和消失的样子

    /// 展开的刘海里的整块内容：
    ///   展开时：等刘海先长大一点（0.05 秒），再从模糊变清楚、从 0.92 倍变成原来大小
    ///   收起时：0.16 秒内先消失，刘海收小时里面不会挤成一团
    static var panel: AnyTransition {
        .asymmetric(
            insertion: look(scale: 0.92, blur: 10, y: -6, anchor: .top).animation(open.delay(isReduced ? 0 : 0.05)),
            removal: look(scale: 0.94, blur: 8, y: -4, anchor: .top).animation(.easeOut(duration: 0.16))
        )
    }
    /// 换标签页：旧的模糊着退下去，新的模糊着浮上来。
    static var swap: AnyTransition { look(scale: 0.96, blur: 8, y: 0, anchor: .center) }
    /// 从刘海下边缘滑出来的一行：歌名、音量条、“等你回答”。
    static var drop: AnyTransition { look(scale: 0.96, blur: 4, y: -10, anchor: .top) }
    /// 歌词换行：新的一句从下面上来，旧的一句往上走。
    static var line: AnyTransition {
        .asymmetric(insertion: look(scale: 1, blur: 3, y: 10, anchor: .center), removal: look(scale: 1, blur: 3, y: -10, anchor: .center))
    }
    /// 下一个 agent 请求：新的从右边来，回答过的往左边走。
    static var next: AnyTransition {
        .asymmetric(insertion: look(scale: 1, blur: 4, x: 60, anchor: .center), removal: look(scale: 1, blur: 4, x: -60, anchor: .center))
    }
    /// 暂存器里的一个文件：放进来时弹出来，移除时缩小消失。
    static var item: AnyTransition { look(scale: 0.5, blur: 4, y: 0, anchor: .center) }

    private static func look(scale: CGFloat, blur: CGFloat, x: CGFloat = 0, y: CGFloat = 0, anchor: UnitPoint) -> AnyTransition {
        if isReduced { return .opacity }
        return .modifier(
            active: Look(scale: scale, blur: blur, x: x, y: y, opacity: 0, anchor: anchor),
            identity: Look(scale: 1, blur: 0, x: 0, y: 0, opacity: 1, anchor: anchor)
        )
    }

    private struct Look: ViewModifier {
        let scale: CGFloat, blur: CGFloat, x: CGFloat, y: CGFloat, opacity: Double, anchor: UnitPoint
        func body(content: Content) -> some View {
            content
                .scaleEffect(scale, anchor: anchor)
                .blur(radius: blur)
                .offset(x: x, y: y)
                .opacity(opacity)
        }
    }
}

/// 刘海里的按钮：按下去缩小一点，松开弹回来。
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !Motion.isReduced ? 0.86 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(Motion.touch, value: configuration.isPressed)
    }
}

extension View {
    /// 鼠标停在上面 → 放大到 scale 倍；移开 → 回到原来大小。
    func liftOnHover(_ scale: CGFloat = 1.06) -> some View { modifier(LiftOnHover(scale: scale)) }
}

private struct LiftOnHover: ViewModifier {
    let scale: CGFloat
    @State private var inside = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(inside && !Motion.isReduced ? scale : 1)
            .animation(Motion.touch, value: inside)
            .onHover { inside = $0 }
    }
}
