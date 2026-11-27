import Foundation

// MARK: - 字数统计

enum WordCounter {
    /// 中文写作习惯：中文字符按字计数，连续英文/数字按词计数。
    static func count(_ text: String) -> Int {
        var total = 0
        var latinRun = 0

        for scalar in text.unicodeScalars {
            let v = scalar.value
            let isLatin = (v >= 65 && v <= 90) || (v >= 97 && v <= 122) || (v >= 48 && v <= 57)
            if isLatin {
                latinRun += 1
            } else {
                if latinRun > 0 { total += 1; latinRun = 0 }
                // 中日韩统一表意文字、扩展区，按单字计数
                if isCJK(v) { total += 1 }
            }
        }
        if latinRun > 0 { total += 1 }
        return total
    }

    private static func isCJK(_ v: UInt32) -> Bool {
        (0x4E00...0x9FFF).contains(v) ||      // 基本汉字
        (0x3400...0x4DBF).contains(v) ||      // 扩展 A
        (0x20000...0x2A6DF).contains(v) ||    // 扩展 B
        (0x2A700...0x2B73F).contains(v) ||    // 扩展 C
        (0x2B740...0x2B81F).contains(v) ||    // 扩展 D
        (0x3040...0x30FF).contains(v) ||      // 日文假名
        (0xAC00...0xD7AF).contains(v)         // 韩文
    }
}

// MARK: - 日期格式化

extension Date {
    var chineseDateTime: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 HH:mm"
        return f.string(from: self)
    }

    var shortDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: self)
    }
}
