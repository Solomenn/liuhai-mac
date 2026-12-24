//
//  AgentApproval.swift
//  LiuHai
//
//  写代码的 agent（Claude Code）要用一个工具、需要你同意时，刘海弹出来问你允许还是拒绝。
//  按时间顺序：
//    1. 刘海启动时，AgentApprovalManager 在本机回环网卡（127.0.0.1）的 47823 端口上等连接（只有这台 Mac 自己能连）
//    2. Claude Code 要弹出“是否允许”时，先运行 PermissionRequest 钩子（scripts/install-claude-code-hook.sh 把它写进 ~/.claude/settings.json）：
//       钩子用 curl 把 Claude Code 交给它的 JSON（里面有 tool_name、tool_input、cwd）原样 POST 到这个端口
//    3. 这次请求是选择题（AskUserQuestion）或计划确认（ExitPlanMode）吗？
//       是 → 马上回给 curl 一个空的 {} → Claude Code 照常在终端里问你（这两种要选选项、看计划，只有“允许 / 拒绝”答不了）
//       不是 → AgentApprovalManager 把它排进 queue → ContentView 看到 queue 变多了，展开刘海，显示 AgentApprovalView
//    4. 你点 ✓ 或 ✗（或者按快捷键：默认 ⌃⌥↩ 允许、⌃⌥⎋ 拒绝）→ 回给 curl 一段 JSON → curl 把它打印出来 → Claude Code 读到“允许”或“拒绝”
//       60 秒内没回答 → 回给 curl 一个空的 {} → Claude Code 当作钩子没有决定，照常在终端里问你
//       你还没回答，Claude Code 那边先取消了 → curl 断开连接 → 这个请求从 queue 里拿掉，面板跟着消失
//    回答之前可以点 ⌃ 形状的按钮先把刘海收起：请求还在，收起的刘海下面有橙色的“等你回答”，鼠标移上去或点刘海就重新展开
//    两个快捷键只在面板展开、并且按钮能点的时候生效：看不见命令时按了不会误允许
//    刘海没在运行时 curl 连不上、什么都不打印，Claude Code 也照常在终端里问你。
//

import Combine
import Defaults
import Foundation
import KeyboardShortcuts
import Network
import SwiftUI
import UniformTypeIdentifiers

extension KeyboardShortcuts.Name {
    /// 允许 agent 的请求。只在面板展开、按钮能点时生效（见 AgentApprovalManager.readyFor）。
    static let agentAllow = Self("agentAllow", default: .init(.return, modifiers: [.control, .option]))
    /// 拒绝 agent 的请求。只在面板展开、按钮能点时生效。
    static let agentDeny = Self("agentDeny", default: .init(.escape, modifiers: [.control, .option]))
}

@MainActor
final class AgentApprovalManager: ObservableObject {
    static let shared = AgentApprovalManager()
    static let port: UInt16 = 47823
    /// 多少秒没点就不等了，让 Claude Code 照常在终端里问。
    static let timeoutSeconds: Double = 60

    /// 面板里的一行。kind 决定颜色：plain 白色；removed 红色，前面带 −；added 绿色，前面带 +。
    struct Line: Identifiable {
        enum Kind { case plain, removed, added }
        let id: Int
        let kind: Kind
        let text: String
    }

    /// 一次“是否允许”的请求。
    struct Request: Identifiable {
        let id = UUID()
        /// Claude Code 要用的工具名，例如 Bash、Edit、Write。
        let toolName: String
        /// 给你看的内容，一行一行从上到下显示，一个字都不剪掉：
        ///   Bash → 要运行的命令
        ///   Edit / MultiEdit → 文件路径，然后是删掉的内容、新加的内容
        ///   Write / NotebookEdit → 文件路径，然后是写进去的内容
        ///   其他工具 → tool_input 的 JSON
        let lines: [Line]
        /// Claude Code 写的这一步在做什么（tool_input 的 description），没有写 → 空字符串。
        let summary: String
        /// Claude Code 当前所在文件夹的名字（cwd 的最后一段）。
        let folder: String
        /// 请求到达的时间，用来算还剩几秒。
        let createdAt = Date()
        let connection: NWConnection
    }

    /// 还没回答的请求，先来的在前面。刘海里显示的是第一个。
    @Published private(set) var queue: [Request] = []

    /// 哪个面板（键：AgentApprovalView 的 viewID）的 ✗ ✓ 现在能点、能点的是哪个请求（值：Request.id）。
    ///   面板展开、显示同一个请求满 1 秒 → 加进来
    ///   换到下一个请求、面板收起、请求没了 → 拿掉
    /// 空的 → 关掉允许、拒绝两个快捷键；不是空的 → 打开。（每个显示器上都有刘海时，会同时有几个面板，所以是字典）
    @Published private(set) var readyFor: [UUID: UUID] = [:] {
        didSet {
            if readyFor.isEmpty {
                KeyboardShortcuts.disable(.agentAllow, .agentDeny)
            } else {
                KeyboardShortcuts.enable(.agentAllow, .agentDeny)
            }
        }
    }

    /// AgentApprovalView 调用：viewID 这个面板的按钮能点了（requestID 是显示着的请求），或者不能点了（requestID 是 nil）。
    func setReady(viewID: UUID, requestID: UUID?) {
        if readyFor[viewID] != requestID { readyFor[viewID] = requestID }
    }

    var current: Request? { queue.first }

    private var listener: NWListener?

    private init() {
        KeyboardShortcuts.onKeyUp(for: .agentAllow) { MainActor.assumeIsolated { AgentApprovalManager.shared.decideByShortcut(allow: true) } }
        KeyboardShortcuts.onKeyUp(for: .agentDeny) { MainActor.assumeIsolated { AgentApprovalManager.shared.decideByShortcut(allow: false) } }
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
    /// 选择题（AskUserQuestion）和计划确认（ExitPlanMode）不排队，马上回一个空的 {}，让 Claude Code 在终端里问。
    private func enqueue(body: Data, connection: NWConnection) {
        let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
        let toolName = json["tool_name"] as? String ?? "?"
        if toolName == "AskUserQuestion" || toolName == "ExitPlanMode" {
            Self.send("{}", over: connection)
            return
        }
        let input = json["tool_input"] as? [String: Any] ?? [:]
        let summary = input["description"] as? String ?? ""
        let folder = ((json["cwd"] as? String) ?? "").split(separator: "/").last.map(String.init) ?? ""
        let request = Request(toolName: toolName, lines: Self.lines(of: input), summary: summary, folder: folder, connection: connection)
        queue.append(request)
        watchForCancel(request.id, connection)
        Task {
            try? await Task.sleep(for: .seconds(Self.timeoutSeconds), tolerance: .zero)   // 不加 tolerance: .zero，系统为了省电会晚几秒才叫醒
            self.reply(to: request.id, json: "{}")
        }
    }

    /// 把 tool_input 变成面板里的一行一行（各种工具显示什么，见 Request.lines）。
    private static func lines(of input: [String: Any]) -> [Line] {
        var parts: [(Line.Kind, String)] = []
        if let command = input["command"] as? String {
            parts.append((.plain, command))
        } else if let path = input["file_path"] as? String ?? input["notebook_path"] as? String {
            parts.append((.plain, path))
            for edit in input["edits"] as? [[String: Any]] ?? [input] {
                if let old = edit["old_string"] as? String, !old.isEmpty { parts.append((.removed, old)) }
                if let new = edit["new_string"] as? String, !new.isEmpty { parts.append((.added, new)) }
            }
            if let content = input["content"] as? String ?? input["new_source"] as? String { parts.append((.added, content)) }
        } else if let data = try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]) {
            parts.append((.plain, String(decoding: data, as: UTF8.self)))
        }
        let split = parts.flatMap { kind, text in text.components(separatedBy: "\n").map { (kind, $0) } }
        return split.enumerated().map { Line(id: $0.offset, kind: $0.element.0, text: $0.element.1) }
    }

    /// 等着看 curl 会不会先断开：断开了（Claude Code 那边取消了）→ 把 id 这个请求从 queue 里拿掉；没断开 → 继续等。
    private func watchForCancel(_ id: UUID, _ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { _, _, isComplete, error in
            Task { @MainActor in
                guard self.queue.contains(where: { $0.id == id }) else { return }
                if isComplete || error != nil {
                    self.queue.removeAll { $0.id == id }
                    connection.cancel()
                } else {
                    self.watchForCancel(id, connection)
                }
            }
        }
    }

    /// 你按了允许（allow 是 true）或拒绝（allow 是 false）的快捷键：
    ///   有一个展开的面板正显示着 queue 里的第一个请求，而且按钮能点 → 回答这个请求
    ///   没有 → 什么都不做
    private func decideByShortcut(allow: Bool) {
        guard let current, readyFor.values.contains(current.id) else { return }
        decide(allow: allow)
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
        Self.send(json, over: queue.remove(at: index).connection)
    }

    /// 把 json 包成 HTTP 回复，从 connection 发给 curl，发完关掉连接。
    private static func send(_ json: String, over connection: NWConnection) {
        let body = Data(json.utf8)
        var response = Data("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
        response.append(body)
        connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
    }
}

/// 刘海展开后显示的“是否允许”，从上到下：
///   工具名和文件夹名，右边是“后面还有几个”和收起按钮
///   要做的事（一行一行，见 AgentApprovalManager.Request.lines），下面一行灰字是 Claude Code 写的说明；放不下时上下滚动
///   左边 ✗（拒绝），右边 ✓（允许），两个按钮分开放在两头，按钮上写着各自的快捷键；中间是一条随时间变短的细条和还剩几秒，60 秒用完时变成 0
/// 每个请求出现后的头 1 秒，✗ 和 ✓ 是灰的、点了没反应，快捷键也不生效：防止面板突然展开时，你本来要点下面窗口的那一下点到了按钮上。
/// （刘海的窗口不会变成当前窗口，系统的悬停提示出不来，所以说明都直接写在面板上）
struct AgentApprovalView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var manager = AgentApprovalManager.shared
    /// 这个面板自己的编号，用来在 AgentApprovalManager.readyFor 里登记“按钮能点了”。
    @State private var viewID = UUID()
    /// 最近显示过的请求，面板消失的动画里用。
    @State private var lastShown: AgentApprovalManager.Request?

    var body: some View {
        // 最后一个请求回答完，manager.current 已经是 nil 了，但面板还要过一小会儿才完全消失 → 这段时间接着显示刚回答的那个，不变成空白
        if let request = manager.current ?? lastShown {
            let ready = manager.readyFor[viewID] == request.id
            ZStack {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: request.toolName == "Bash" ? "terminal" : "doc.text")
                        Text(verbatim: request.folder.isEmpty ? request.toolName : "\(request.toolName) · \(request.folder)")
                            .lineLimit(1)
                        Spacer()
                        if manager.queue.count > 1 {
                            Text("\(manager.queue.count - 1) more waiting")
                                .font(.system(size: 11))
                        }
                        Button {
                            manager.setReady(viewID: viewID, requestID: nil)
                            vm.close()
                        } label: {
                            Image(systemName: "chevron.up")
                                .frame(width: 24, height: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(Text("Hide for now"))
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.gray)

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(request.lines) { line in
                                lineView(line)
                            }
                            if !request.summary.isEmpty {
                                Text(verbatim: request.summary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.gray)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicatorsFlash(onAppear: true)

                    HStack(spacing: 16) {
                        decisionButton(icon: "xmark", label: "Deny", color: .red, name: .agentDeny) { decide(request, allow: false) }
                            .disabled(!ready)
                            .opacity(ready ? 1 : 0.4)
                        countdown(for: request)
                        decisionButton(icon: "checkmark", label: "Allow", color: .green, name: .agentAllow) { decide(request, allow: true) }
                            .disabled(!ready)
                            .opacity(ready ? 1 : 0.4)
                    }
                }
                .id(request.id)
                .transition(Motion.next)   // 换到下一个请求 → 新的从右边来，回答过的往左边走
            }
            .animation(Motion.content, value: request.id)
            .animation(.easeOut(duration: 0.25), value: ready)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
            // 暂存器开着 → 文件拖到这个面板上松手，也放进暂存器，面板留着等你回答；暂存器关掉了 → 不收
            .conditionalModifier(Defaults[.boringShelf]) { view in
                view
                    .overlay {
                        if vm.dragDetectorTargeting {
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.accentColor.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [10]))
                                .padding(-8)   // 虚线框画在内容外面一圈，不压住文字和按钮
                                .allowsHitTesting(false)
                        }
                    }
                    .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
                        vm.dropEvent = true
                        ShelfStateViewModel.shared.load(providers)
                        return true
                    }
            }
            .task(id: request.id) {
                lastShown = request
                manager.setReady(viewID: viewID, requestID: nil)
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { manager.setReady(viewID: viewID, requestID: request.id) }
            }
            .onDisappear { manager.setReady(viewID: viewID, requestID: nil) }
        }
    }

    /// 点了 ✗ 或 ✓。只有点的那个面板正显示着现在排第一的请求、而且按钮能点时才回答：
    /// 换到下一个请求的动画里，回答过的面板还没完全消失，这时又点到它上面的按钮 → 什么都不做，不会替下一个请求回答。
    private func decide(_ request: AgentApprovalManager.Request, allow: Bool) {
        guard manager.current?.id == request.id, manager.readyFor[viewID] == request.id else { return }
        manager.decide(allow: allow)
    }

    /// ✗ 和 ✓ 中间的倒计时：一条随时间变短的细条，右边写着还剩几秒。
    private func countdown(for request: AgentApprovalManager.Request) -> some View {
        TimelineView(.animation(minimumInterval: 0.5)) { timeline in
            let left = max(0, AgentApprovalManager.timeoutSeconds - timeline.date.timeIntervalSince(request.createdAt))
            HStack(spacing: 8) {
                GeometryReader { geo in
                    Capsule()
                        .fill(Color.gray.opacity(0.6))
                        .frame(width: geo.size.width * left / AgentApprovalManager.timeoutSeconds)
                        .animation(.linear(duration: 0.5), value: left)   // 每半秒算一次，中间匀速变短
                }
                .frame(height: 3)
                Text("\(Int(left.rounded())) s left")
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.gray)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(Motion.content, value: Int(left.rounded()))
                    .fixedSize()
            }
        }
    }

    /// 要做的事里的一行（颜色和前面的 − +，见 AgentApprovalManager.Line）。
    private func lineView(_ line: AgentApprovalManager.Line) -> some View {
        let (prefix, color): (String, Color) = switch line.kind {
        case .plain: ("", .white)
        case .removed: ("− ", .red)
        case .added: ("+ ", .green)
        }
        return Text(verbatim: prefix + line.text)
            .font(.system(size: 13, design: .monospaced))
            .foregroundStyle(color)
            .textSelection(.enabled)
    }

    /// ✗ 或 ✓ 按钮：图标右边用小字写着这个按钮的快捷键（例如 ⌃⌥↩），设置里把快捷键清空了就只有图标。label 给旁白（VoiceOver）念。
    private func decisionButton(icon: String, label: LocalizedStringKey, color: Color, name: KeyboardShortcuts.Name, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                if let shortcut = KeyboardShortcuts.getShortcut(for: name) {
                    Text(verbatim: "\(shortcut)")
                        .font(.system(size: 11, weight: .medium))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 96, height: 30)
            .background(Capsule().fill(color.opacity(0.85)))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(label))
    }
}

/// 收起的刘海下面的橙色“等你回答”：表示 agent 还在等。鼠标移到刘海上或点刘海，刘海展开，显示 AgentApprovalView。
struct AgentPendingMarker: View {
    @ObservedObject var manager = AgentApprovalManager.shared

    var body: some View {
        if manager.current != nil {
            HStack(spacing: 4) {
                Image(systemName: "terminal.fill")
                if manager.queue.count > 1 {
                    Text("\(manager.queue.count) waiting for you")
                } else {
                    Text("Waiting for you")
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.orange)
            .frame(height: 16)
            .padding(.bottom, 6)
            // 晚 0.2 秒再出现：请求刚来时刘海马上会展开，不用先闪一下这行字；展开以后又收起来，才看得到它
            .transition(.asymmetric(insertion: Motion.drop.animation(Motion.content.delay(0.2)), removal: .opacity.animation(.easeOut(duration: 0.1))))
        }
    }
}
