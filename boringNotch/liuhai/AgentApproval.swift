//
//  AgentApproval.swift
//  LiuHai
//
//  写代码的 agent（Claude Code）要用一个工具、需要你同意时，刘海弹出来问你允许还是拒绝。
//  按时间顺序：
//    1. 刘海启动时，AgentApprovalManager 在本机回环网卡（127.0.0.1）的 47823 端口上等连接（只有这台 Mac 自己能连）
//    2. Claude Code 要弹出“是否允许”时，先运行 PermissionRequest 钩子（scripts/install-claude-code-hook.sh 把它写进 ~/.claude/settings.json）：
//       钩子用 curl 把 Claude Code 交给它的 JSON（里面有 tool_name、tool_input、cwd）原样 POST 到这个端口
//    3. AgentApprovalManager 把这次请求排进 queue → ContentView 看到 queue 不是空的，展开刘海，显示 AgentApprovalView
//    4. 你点 ✓ 或 ✗（或者按快捷键：默认 ⌃⌥↩ 允许、⌃⌥⎋ 拒绝）→ 回给 curl 一段 JSON → curl 把它打印出来 → Claude Code 读到“允许”或“拒绝”
//       60 秒内没回答 → 回给 curl 一个空的 {} → Claude Code 当作钩子没有决定，照常在终端里问你
//    回答之前可以点 ⌃ 形状的按钮先把刘海收起：请求还在，收起的刘海下面有一个橙色的终端图标，鼠标移上去或点刘海就重新展开
//    刘海没在运行时 curl 连不上、什么都不打印，Claude Code 也照常在终端里问你。
//

import Combine
import Foundation
import KeyboardShortcuts
import Network
import SwiftUI

extension KeyboardShortcuts.Name {
    /// 允许 agent 的请求。只在有请求等你回答时生效（见 AgentApprovalManager.queue）。
    static let agentAllow = Self("agentAllow", default: .init(.return, modifiers: [.control, .option]))
    /// 拒绝 agent 的请求。只在有请求等你回答时生效。
    static let agentDeny = Self("agentDeny", default: .init(.escape, modifiers: [.control, .option]))
}

@MainActor
final class AgentApprovalManager: ObservableObject {
    static let shared = AgentApprovalManager()
    static let port: UInt16 = 47823
    /// 多少秒没点就不等了，让 Claude Code 照常在终端里问。
    static let timeoutSeconds: Double = 60

    /// 一次“是否允许”的请求。
    struct Request: Identifiable {
        let id = UUID()
        /// Claude Code 要用的工具名，例如 Bash、Edit、Write。
        let toolName: String
        /// 给你看的内容：Bash 是要运行的命令，Edit / Write 是要改的文件路径，其他工具是 tool_input 的 JSON。
        let detail: String
        /// Claude Code 写的这一步在做什么（tool_input 的 description），没有写 → 空字符串。
        let summary: String
        /// Claude Code 当前所在文件夹的名字（cwd 的最后一段）。
        let folder: String
        /// 请求到达的时间，用来算还剩几秒。
        let createdAt = Date()
        let connection: NWConnection
    }

    /// 还没回答的请求，先来的在前面。刘海里显示的是第一个。
    /// 变成空的 → 关掉允许、拒绝两个快捷键（不占用别的程序的按键）；不是空的 → 打开。
    @Published private(set) var queue: [Request] = [] {
        didSet {
            if queue.isEmpty {
                KeyboardShortcuts.disable(.agentAllow, .agentDeny)
            } else {
                KeyboardShortcuts.enable(.agentAllow, .agentDeny)
            }
        }
    }
    var current: Request? { queue.first }

    private var listener: NWListener?

    private init() {
        KeyboardShortcuts.onKeyUp(for: .agentAllow) { MainActor.assumeIsolated { AgentApprovalManager.shared.decide(allow: true) } }
        KeyboardShortcuts.onKeyUp(for: .agentDeny) { MainActor.assumeIsolated { AgentApprovalManager.shared.decide(allow: false) } }
        KeyboardShortcuts.disable(.agentAllow, .agentDeny)
        start()
    }

    /// 在 127.0.0.1:47823 上等连接。端口被占用等原因开不起来 → 打印原因，这个功能不可用，刘海其他功能照常。
    private func start() {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback   // 只在本机回环网卡上等连接，别的电脑连不进来
        parameters.allowLocalEndpointReuse = true       // 刘海刚退出又马上打开时，端口还没完全放开也能用
        do {
            let listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: Self.port)!)
            listener.newConnectionHandler = { connection in
                Task { @MainActor in AgentApprovalManager.shared.accept(connection) }
            }
            listener.stateUpdateHandler = { state in
                if case .failed(let error) = state { NSLog("[LiuHai] agent 端口 \(Self.port) 开不起来：\(error)") }
            }
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            NSLog("[LiuHai] agent 端口 \(Self.port) 开不起来：\(error)")
        }
    }

    /// 来了一个连接：读完整个 HTTP 请求，取出请求体（Claude Code 的 JSON），排进 queue。
    private func accept(_ connection: NWConnection) {
        connection.start(queue: .main)
        receive(connection, buffer: Data())
    }

    /// 一直读，直到读到完整的请求头（以空行结束）和 Content-Length 那么长的请求体；超过 1 MB 或连接断了 → 关掉连接，不排队。
    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
            Task { @MainActor in
                var buffer = buffer
                if let data { buffer.append(data) }
                if let body = Self.completeBody(buffer) {
                    self.enqueue(body: body, connection: connection)
                } else if error != nil || isComplete || buffer.count > 1_000_000 {
                    connection.cancel()
                } else {
                    self.receive(connection, buffer: buffer)
                }
            }
        }
    }

    /// buffer 里已经有完整的 HTTP 请求 → 返回请求体；还不完整 → 返回 nil。
    private static func completeBody(_ buffer: Data) -> Data? {
        guard let headerEnd = buffer.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let header = String(decoding: buffer[..<headerEnd.lowerBound], as: UTF8.self).lowercased()
        var length = 0
        for line in header.components(separatedBy: "\r\n") where line.hasPrefix("content-length:") {
            length = Int(line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) ?? 0
        }
        let body = buffer[headerEnd.upperBound...]
        return body.count >= length ? Data(body.prefix(length)) : nil
    }

    /// 把 Claude Code 的 JSON 变成一个 Request 排进 queue，并且开始计时：60 秒后它还在 queue 里 → 回一个空的 {}。
    private func enqueue(body: Data, connection: NWConnection) {
        let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
        let toolName = json["tool_name"] as? String ?? "?"
        let input = json["tool_input"] as? [String: Any] ?? [:]
        let detail: String
        if let command = input["command"] as? String {
            detail = command
        } else if let path = input["file_path"] as? String ?? input["notebook_path"] as? String {
            detail = path
        } else if let data = try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys]) {
            detail = String(decoding: data, as: UTF8.self)
        } else {
            detail = ""
        }
        let summary = input["description"] as? String ?? ""
        let folder = ((json["cwd"] as? String) ?? "").split(separator: "/").last.map(String.init) ?? ""
        let request = Request(toolName: toolName, detail: String(detail.prefix(600)), summary: summary, folder: folder, connection: connection)
        queue.append(request)
        Task {
            try? await Task.sleep(for: .seconds(Self.timeoutSeconds))
            self.reply(to: request.id, json: "{}")
        }
    }

    /// 你在刘海里点了 ✓（allow 是 true）或 ✗（allow 是 false）：回答 queue 里的第一个请求。
    func decide(allow: Bool) {
        guard let request = current else { return }
        let decision = allow
            ? #"{"behavior":"allow"}"#
            : #"{"behavior":"deny","message":"用户在刘海里点了拒绝"}"#
        reply(to: request.id, json: #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":\#(decision)}}"#)
    }

    /// 把 json 作为 HTTP 回复发给这个请求的 curl，发完关掉连接，并把它从 queue 里拿掉。这个请求已经回答过了 → 什么都不做。
    private func reply(to id: UUID, json: String) {
        guard let index = queue.firstIndex(where: { $0.id == id }) else { return }
        let connection = queue.remove(at: index).connection
        let body = Data(json.utf8)
        var response = Data("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
        response.append(body)
        connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
    }
}

/// 刘海展开后显示的“是否允许”，从上到下：
///   工具名和文件夹名，右边是“后面还有几个”和收起按钮
///   要运行的命令（或要改的文件），下面一行灰字是 Claude Code 写的说明
///   一条随时间变短的细条：60 秒用完时变成 0
///   左边 ✗（拒绝），右边 ✓（允许），两个按钮分开放在两头，按钮上写着各自的快捷键
/// 每个请求出现后的头 1 秒，✗ 和 ✓ 是灰的、点了没反应：防止面板突然展开时，你本来要点下面窗口的那一下点到了按钮上。
struct AgentApprovalView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var manager = AgentApprovalManager.shared
    /// 当前这个请求的按钮能不能点：请求出现 1 秒后变成 true，换到下一个请求时重新变成 false。
    @State private var buttonsReady = false

    var body: some View {
        if let request = manager.current {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: request.toolName == "Bash" ? "terminal" : "doc.text")
                    Text(request.folder.isEmpty ? request.toolName : "\(request.toolName) · \(request.folder)")
                        .lineLimit(1)
                    Spacer()
                    if manager.queue.count > 1 {
                        Text("+\(manager.queue.count - 1)")
                            .help(String(localized: "\(manager.queue.count - 1) more waiting"))
                    }
                    Button {
                        vm.close()
                    } label: {
                        Image(systemName: "chevron.up")
                            .frame(width: 24, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "Hide for now"))
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.gray)

                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(request.detail)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(.white)
                            .textSelection(.enabled)
                        if !request.summary.isEmpty {
                            Text(request.summary)
                                .font(.system(size: 12))
                                .foregroundStyle(.gray)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                TimelineView(.animation(minimumInterval: 0.5)) { timeline in
                    let left = max(0, AgentApprovalManager.timeoutSeconds - timeline.date.timeIntervalSince(request.createdAt))
                    GeometryReader { geo in
                        Capsule()
                            .fill(Color.gray.opacity(0.6))
                            .frame(width: geo.size.width * left / AgentApprovalManager.timeoutSeconds)
                    }
                    .frame(height: 3)
                    .help(String(localized: "\(Int(left.rounded())) s left"))
                }

                HStack {
                    decisionButton(icon: "xmark", color: .red, name: .agentDeny) { manager.decide(allow: false) }
                    Spacer()
                    decisionButton(icon: "checkmark", color: .green, name: .agentAllow) { manager.decide(allow: true) }
                }
                .disabled(!buttonsReady)
                .opacity(buttonsReady ? 1 : 0.4)
            }
            .padding(.top, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .task(id: request.id) {
                buttonsReady = false
                try? await Task.sleep(for: .seconds(1))
                buttonsReady = true
            }
        }
    }

    /// ✗ 或 ✓ 按钮：图标右边用小字写着这个按钮的快捷键（例如 ⌃⌥↩），设置里把快捷键清空了就只有图标。
    /// （刘海的窗口不会变成当前窗口，系统的悬停提示出不来，所以快捷键直接写在按钮上）
    private func decisionButton(icon: String, color: Color, name: KeyboardShortcuts.Name, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                if let shortcut = KeyboardShortcuts.getShortcut(for: name) {
                    Text("\(shortcut)")
                        .font(.system(size: 11, weight: .medium))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 96, height: 30)
            .background(Capsule().fill(color.opacity(0.85)))
        }
        .buttonStyle(.plain)
    }
}

/// 收起的刘海下面的橙色终端图标：表示 agent 还在等你回答。鼠标移到刘海上或点刘海，刘海展开，显示 AgentApprovalView。
struct AgentPendingMarker: View {
    @ObservedObject var manager = AgentApprovalManager.shared

    var body: some View {
        if manager.current != nil {
            HStack(spacing: 4) {
                Image(systemName: "terminal.fill")
                if manager.queue.count > 1 { Text("\(manager.queue.count)") }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.orange)
            .frame(height: 16)
            .padding(.bottom, 4)
            .help(String(localized: "Claude Code is waiting for your answer"))
        }
    }
}
