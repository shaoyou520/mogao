import AppKit
import SwiftUI

/// 与当前第一响应者（NSTextView）交互：读取选中范围与文字。
/// 注意：应用 AI 结果时不直接改 NSTextView，而是基于捕获的 range 回写 SwiftUI binding，
/// 避免 TextEditor 与 binding 状态不一致。
enum TextSelection {
    static func currentSelection() -> (range: NSRange, text: String)? {
        guard let tv = currentTextView(), tv.selectedRange.length > 0 else { return nil }
        let range = tv.selectedRange
        let text = (tv.string as NSString).substring(with: range)
        return (range, text)
    }

    static func currentCursor() -> NSRange? {
        currentTextView()?.selectedRange
    }

    private static func currentTextView() -> NSTextView? {
        guard let window = NSApp.keyWindow,
              let responder = window.firstResponder,
              let tv = responder as? NSTextView else { return nil }
        return tv
    }
}

/// 基于 UTF-16 range 对 Swift String 做安全替换（NSString 的 range 按 UTF-16 计）
func replaceUTF16(in string: String, range: NSRange, with replacement: String) -> String {
    let ns = string as NSString
    let loc = min(max(range.location, 0), ns.length)
    let len = min(max(range.length, 0), ns.length - loc)
    return ns.replacingCharacters(in: NSRange(location: loc, length: len), with: replacement)
}
