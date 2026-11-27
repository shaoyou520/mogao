import Foundation
import AppKit

/// 小说文件导入：支持 TXT / Markdown，按常见章节标题规则切分章节。
enum ImportService {

    static let supportedExtensions = ["txt", "md", "markdown"]

    struct ImportedNovel {
        var title: String
        var author: String = ""
        var chapters: [Chapter] = []
    }

    // MARK: - 弹出文件选择面板

    /// 返回用户选中的文件 URL（可多选）
    static func chooseFiles() -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "导入小说"
        panel.message = "选择 TXT 或 Markdown 小说文件（可多选）"
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.plainText, .init(filenameExtension: "md")!, .init(filenameExtension: "txt")!]
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    // MARK: - 导入入口

    /// 从文件列表导入，返回成功解析的小说
    static func importFiles(_ urls: [URL]) -> [ImportedNovel] {
        urls.compactMap { importFile($0) }
    }

    static func importFile(_ url: URL) -> ImportedNovel? {
        let ext = url.pathExtension.lowercased()
        guard supportedExtensions.contains(ext) else { return nil }
        guard let text = readText(from: url) else { return nil }

        let baseName = url.deletingPathExtension().lastPathComponent
        return parse(text, fallbackTitle: baseName)
    }

    // MARK: - 文本读取（多编码回退）

    private static func readText(from url: URL) -> String? {
        // UTF-8 优先，失败再尝试常见中文编码（GB18030 / Big5）
        if let s = try? String(contentsOf: url, encoding: .utf8) { return s }
        // NSStringEncoding 常量值：GB18030 = 2147483654, Big5 = 2147483649
        let chineseRawEncodings: [UInt] = [2147483654, 2147483649]
        for raw in chineseRawEncodings {
            let enc = String.Encoding(rawValue: raw)
            if let s = try? String(contentsOf: url, encoding: enc) { return s }
        }
        return nil
    }

    // MARK: - 解析

    /// 把纯文本按章节标题切分为小说。
    static func parse(_ raw: String, fallbackTitle: String) -> ImportedNovel {
        var text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        text = text.replacingOccurrences(of: "\r", with: "\n")

        // 提取书名 / 作者：Markdown 一级标题优先，否则取开头独立的标题行
        var title = fallbackTitle
        var author = ""
        var lines = text.components(separatedBy: "\n")

        // 找书名：第一个 markdown "# " 行，或前 8 行里独立且较短的非空行
        var titleLineIndex: Int? = nil
        for (i, line) in lines.enumerated().prefix(12) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("# ") {
                title = String(t.dropFirst(2).trimmingCharacters(in: .whitespaces))
                titleLineIndex = i
                break
            }
        }
        if titleLineIndex == nil {
            for (i, line) in lines.enumerated().prefix(8) {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.isEmpty { continue }
                if isChapterHeading(t) { break }
                // 像书名的短行
                if t.count <= 30 && !t.contains("http") {
                    title = t
                    titleLineIndex = i
                }
                break
            }
        }

        // 提取作者：形如「作者：xxx」/「作者 xxx」
        for line in lines.prefix(15) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.contains("作者") {
                let cleaned = t
                    .replacingOccurrences(of: "作者", with: "")
                    .trimmingCharacters(in: CharacterSet(charactersIn: "：: 　"))
                if !cleaned.isEmpty && cleaned.count <= 30 {
                    author = cleaned
                    break
                }
            }
        }

        if let idx = titleLineIndex, idx < lines.count {
            lines.remove(at: idx)
        }

        // 按章节标题切分
        var chapters: [Chapter] = []
        var currentTitle: String? = nil
        var buffer: [String] = []

        func flush() {
            guard let ct = currentTitle else { return }
            let content = buffer.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            var ch = Chapter()
            ch.title = ct
            ch.content = content
            ch.status = content.isEmpty ? .outline : .done
            chapters.append(ch)
            buffer = []
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let heading = chapterHeading(from: trimmed) {
                flush()
                currentTitle = heading
            } else if currentTitle != nil {
                buffer.append(line)
            }
            // 标题行之前的前言内容丢弃（简介/目录）
        }
        flush()

        // 未识别到章节：整篇作为一个章节
        if chapters.isEmpty {
            let content = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !content.isEmpty {
                var ch = Chapter()
                ch.title = "正文"
                ch.content = content
                ch.status = .done
                chapters.append(ch)
            }
        }

        return ImportedNovel(title: title, author: author, chapters: chapters)
    }

    // MARK: - 章节标题识别

    /// 返回章节标题（去掉 markdown # 前缀），非章节行返回 nil
    private static func chapterHeading(from line: String) -> String? {
        if line.isEmpty { return nil }

        // Markdown 标题：# / ## / ### 视为章节
        if line.hasPrefix("#") {
            let hashes = line.prefix(while: { $0 == "#" }).count
            if hashes >= 1 && hashes <= 6 {
                let t = String(line.dropFirst(hashes)).trimmingCharacters(in: .whitespaces)
                if !t.isEmpty { return t }
            }
        }

        if isChapterHeading(line) { return line }
        return nil
    }

    private static func isChapterHeading(_ line: String) -> Bool {
        // 长度限制，避免把正文长句误判为标题
        guard line.count <= 40 else { return false }

        let patterns = [
            #"^第[0-9零一二三四五六七八九十百千两]+[章节回卷篇部集].*"#,
            #"^[（(]?[0-9]+[)）]?[.、．:：\s].{0,30}$"#,
            #"^(序章|楔子|序言|前言|引子|番外.*|尾声|后记|终章|结局|番外篇.*)$"#,
            #"^Chapter\s+[0-9]+.*$"#,
            #"^CHAPTER\s+[0-9]+.*$"#,
            #"^卷[一二三四五六七八九十0-9]+.*$"#
        ]
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p),
               re.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
                return true
            }
        }
        return false
    }

    /// 从导入结果组装成 Novel（含默认卷）
    static func makeNovel(from imported: ImportedNovel) -> Novel {
        var novel = Novel()
        novel.title = imported.title
        novel.author = imported.author
        let volume = Volume(title: "正文")
        var chapters = imported.chapters
        for i in chapters.indices { chapters[i].volumeID = volume.id }
        novel.chapters = chapters
        novel.volumes = [volume]
        return novel
    }
}
