//
//  Constants.swift
//  boringNotch
//
//  Created by Richard Kunkli on 16/08/2024.
//

import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    static let clipboardHistoryPanel = Self("clipboardHistoryPanel", default: .init(.c, modifiers: [.shift, .command]))
    static let toggleMicrophone = Self("toggleMicrophone", default: .init(.f5, modifiers: [.function]))
    static let decreaseBacklight = Self("decreaseBacklight", default: .init(.f1, modifiers: [.command]))
    static let increaseBacklight = Self("increaseBacklight", default: .init(.f2, modifiers: [.command]))
    // 默认用 ⌃⌥：原来的 ⇧⌘H、⇧⌘I 在访达里是「个人」和「iCloud 云盘」，会被刘海抢走。
    // 名字里带 V2：KeyboardShortcuts 第一次运行就把默认值存进设置，名字不换的话，装过旧版的 Mac 会一直用 ⇧⌘H、⇧⌘I
    static let toggleSneakPeek = Self("toggleSneakPeekV2", default: .init(.h, modifiers: [.control, .option]))
    static let toggleNotchOpen = Self("toggleNotchOpenV2", default: .init(.i, modifiers: [.control, .option]))
}
