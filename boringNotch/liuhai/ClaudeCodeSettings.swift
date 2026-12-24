//
//  ClaudeCodeSettings.swift
//  LiuHai
//
//  设置窗口里的「Claude Code」页：
//    上面：一句说明，加一个“复制安装命令”按钮。点了 → 把安装钩子的命令放进剪贴板，按钮文字变成“已复制” 2 秒
//      （刘海在沙盒里，改不了 ~/.claude/settings.json，所以要你在终端里运行这条命令，见 scripts/install-claude-code-hook.sh）
//    下面：允许、拒绝两个快捷键，可以改。只在有请求等你回答时生效（见 liuhai/AgentApproval.swift）。
//

import AppKit
import KeyboardShortcuts
import SwiftUI

struct ClaudeCodeSettings: View {
    static let installCommand = "curl -fsSL https://raw.githubusercontent.com/Solomenn/liuhai-mac/main/scripts/install-claude-code-hook.sh | bash"

    /// 刚点过“复制安装命令”：true 的 2 秒里按钮显示“已复制”。
    @State private var copied = false

    var body: some View {
        Form {
            Section {
                Text("Run the copied command once in Terminal. After that, when Claude Code asks for permission, the notch expands so you can allow or deny. If you don't answer within 60 seconds, or LiuHai isn't running, Claude Code asks in Terminal as usual.")
                    .foregroundStyle(.secondary)
                HStack {
                    Text(Self.installCommand)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(Self.installCommand, forType: .string)
                        copied = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copied = false
                        }
                    } label: {
                        Label(copied ? LocalizedStringKey("Copied") : LocalizedStringKey("Copy install command"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                }
            } header: {
                Text("Ask in the notch")
            }
            Section {
                KeyboardShortcuts.Recorder("Allow:", name: .agentAllow)
                KeyboardShortcuts.Recorder("Deny:", name: .agentDeny)
            } header: {
                Text("Keyboard shortcuts")
            } footer: {
                Text("Only active while a request is waiting for your answer.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Claude Code")
    }
}
