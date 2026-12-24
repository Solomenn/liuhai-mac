// 测试用：模拟鼠标
// 用法：Mouse ax 进程编号 0（列出旁白能读到的按钮）/ media 键的编号 0（按媒体键）/ release 0 0（松开所有修饰键）/ down x y / move x y / up x y / click x y / hover x y / dclick x y / rclick x y / mclick x y / scroll x y 行数 / key 键码 0 0 / ctrl 键码 0 0（按住 ⌃ 再按这个键）/ chord 键码 0 0（按住 ⌃⌥ 再按这个键）/ cmd 键码 0 0（按住 ⌘ 再按这个键）/ cmdshift 键码 0 0（按住 ⌘⇧ 再按这个键）
// （x、y 以主屏幕左上角为原点；scroll 的行数为负是往下滚）
import AppKit
import Foundation

@main
enum Main {
    static func main() {
        let a = CommandLine.arguments
        let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!)
        func post(_ type: CGEventType) {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .left)?
                .post(tap: .cghidEventTap)
        }
        switch a[1] {
        case "down":
            post(.mouseMoved); usleep(150_000); post(.leftMouseDown)
        case "move":
            post(.leftMouseDragged)
        case "up":
            post(.leftMouseUp)
        case "click":
            post(.mouseMoved); usleep(150_000); post(.leftMouseDown); usleep(80_000); post(.leftMouseUp)
        case "dclick":
            post(.mouseMoved); usleep(150_000)
            for n in 1...2 {
                for t in [CGEventType.leftMouseDown, .leftMouseUp] {
                    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
                    e?.setIntegerValueField(.mouseEventClickState, value: Int64(n))
                    e?.post(tap: .cghidEventTap)
                    usleep(40_000)
                }
            }
        case "cmdclick":   // 按住 ⌘ 点一下
            post(.mouseMoved); usleep(150_000)
            for t in [CGEventType.leftMouseDown, .leftMouseUp] {
                let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
                e?.flags = .maskCommand
                e?.setIntegerValueField(.mouseEventClickState, value: 1)
                e?.post(tap: .cghidEventTap)
                usleep(80_000)
            }
        case "hover":
            post(.mouseMoved)
        case "rclick":
            func postR(_ type: CGEventType) {
                CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .right)?.post(tap: .cghidEventTap)
            }
            post(.mouseMoved); usleep(150_000); postR(.rightMouseDown); usleep(80_000); postR(.rightMouseUp)
        case "mclick":
            func postM(_ type: CGEventType) {
                CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .center)?.post(tap: .cghidEventTap)
            }
            post(.mouseMoved); usleep(150_000); postM(.otherMouseDown); usleep(80_000); postM(.otherMouseUp)
        case "scroll":
            post(.mouseMoved); usleep(150_000)
            let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: Int32(a[4])!, wheel2: 0, wheel3: 0)
            e?.location = p
            e?.post(tap: .cghidEventTap)
        case "key":
            let code = CGKeyCode(a[2])!
            CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)?.post(tap: .cghidEventTap)
            usleep(50_000)
            CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)?.post(tap: .cghidEventTap)
        case "cmd", "cmdshift":     // 按住 ⌘（cmdshift：⌘⇧）再按键码 a[2] 那个键
            let code = CGKeyCode(a[2])!
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                e?.flags = a[1] == "cmd" ? .maskCommand : [.maskCommand, .maskShift]
                e?.post(tap: .cghidEventTap)
                usleep(50_000)
            }
        case "ctrl":    // 按住 ⌃ 再按键码 a[2] 那个键（⌃→ ⌃← 是切换桌面）
            let code = CGKeyCode(a[2])!
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                e?.flags = [.maskControl]
                if (123...126).contains(code) { e?.flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }
                e?.post(tap: .cghidEventTap)
                usleep(50_000)
            }
        case "chord":   // 按住 ⌃⌥ 再按键码 a[2] 那个键
            let code = CGKeyCode(a[2])!
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                e?.flags = [.maskControl, .maskAlternate]
                // 方向键（键码 123 到 126）：真键盘按下时还带着 fn 和数字键盘两个标记，照样带上
                if (123...126).contains(code) { e?.flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }
                e?.post(tap: .cghidEventTap)
                usleep(50_000)
            }
            releaseModifiers()
        case "media":   // 按一下媒体键：a[2] 是键的编号（0 音量加、1 音量减、7 静音、2 亮度加、3 亮度减）
            for down in [true, false] {
                let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
                let data1 = (Int(a[2])! << 16) | ((down ? 0xA : 0xB) << 8)
                NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)?
                    .cgEvent?.post(tap: .cghidEventTap)
                usleep(50_000)
            }
        case "ax":   // 列出进程 a[2] 的窗口里旁白能读到的按钮：角色 | 名字 | 位置
            func attr(_ e: AXUIElement, _ n: String) -> CFTypeRef? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, n as CFString, &v); return v }
            func walk(_ e: AXUIElement, _ depth: Int) {
                let role = attr(e, "AXRole") as? String ?? "?"
                if ["AXButton", "AXMenuButton", "AXSlider", "AXImage", "AXStaticText", "AXCheckBox"].contains(role) {
                    var pos = CGPoint.zero, size = CGSize.zero
                    if let v = attr(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &pos) }
                    if let v = attr(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &size) }
                    let name = ["AXTitle", "AXDescription", "AXHelp"].compactMap { attr(e, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " / ")
                    let value = (attr(e, "AXValue") as? String) ?? ""
                    print("\(role) | \(name) | \(value) | \(Int(pos.x)),\(Int(pos.y)) \(Int(size.width))x\(Int(size.height))")
                }
                if depth < 40 { for c in attr(e, "AXChildren") as? [AXUIElement] ?? [] { walk(c, depth + 1) } }
            }
            for w in attr(AXUIElementCreateApplication(pid_t(a[2])!), "AXWindows") as? [AXUIElement] ?? [] { print("== 窗口"); walk(w, 0) }
        case "release":  // 松开所有修饰键
            releaseModifiers()
        default:
            break
        }
        usleep(60_000)
    }

    /// 松开 ⌃⌥⇧⌘：给这四个键各发一次“松开”。上面 chord 发的按键带着 ⌃⌥ 标记，系统会以为 ⌃ 还按着，
    /// 之后点鼠标都变成按住 ⌃ 点（弹出右键菜单），所以发完快捷键、每轮测试开始时都松开一次
    static func releaseModifiers() {
        for code: CGKeyCode in [59, 58, 56, 55, 62, 61, 60, 54] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)
            e?.flags = []
            e?.post(tap: .cghidEventTap)
            usleep(20_000)
        }
    }
}
