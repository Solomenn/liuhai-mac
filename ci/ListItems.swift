// 测试用：列出菜单栏右侧所有图标的窗口（窗口层级 25 就是菜单栏图标），每行：程序名 x y 宽 高（左上角为原点）
import CoreGraphics
import Foundation

let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list where (w[kCGWindowLayer as String] as? Int) == 25 {
    let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
    let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
    print(owner.replacingOccurrences(of: " ", with: "_"), Int(b["X"] ?? 0), Int(b["Y"] ?? 0), Int(b["Width"] ?? 0), Int(b["Height"] ?? 0))
}
