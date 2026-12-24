//
//  QuickLookService.swift
//  boringNotch
//
//  Created by Alexander on 2025-10-07.
//
//  暂存器的「快速查看」：直接打开系统的预览窗口 QLPreviewPanel。
//    （原来用 SwiftUI 的 quickLookPreview，它要求刘海的窗口是当前窗口，而刘海的窗口从来不会变成当前窗口，所以什么都不出现）
//  按时间顺序：收起刘海、把程序切到前台（NotchDialog.prepare）→ 打开预览窗口 → 用户按 Esc、空格或点关闭 → 把程序切回后台（NotchDialog.finish）
//

import AppKit
import QuickLookUI

@MainActor
final class QuickLookService: NSObject {
    static let shared = QuickLookService()

    private var urls: [URL] = []
    /// 开始访问了、预览窗口关掉时要停止访问的文件（沙盒要求）。
    private var accessingURLs: [URL] = []

    /// 打开预览窗口，显示 urls 里的第一个，左右方向键换别的。
    func show(urls: [URL]) {
        guard !urls.isEmpty, let panel = QLPreviewPanel.shared() else { return }
        stopAccessing()
        accessingURLs = urls.filter { $0.isFileURL && $0.startAccessingSecurityScopedResource() }
        self.urls = urls

        NotchDialog.prepare()
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: panel)
        NotificationCenter.default.addObserver(self, selector: #selector(panelWillClose), name: NSWindow.willCloseNotification, object: panel)
        panel.dataSource = self
        panel.reloadData()
        panel.currentPreviewItemIndex = 0
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func panelWillClose(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: notification.object)
        stopAccessing()
        NotchDialog.finish()
    }

    private func stopAccessing() {
        for url in accessingURLs { url.stopAccessingSecurityScopedResource() }
        accessingURLs.removeAll()
    }
}

extension QuickLookService: @preconcurrency QLPreviewPanelDataSource {
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { urls.count }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        urls.indices.contains(index) ? urls[index] as NSURL : nil
    }
}
