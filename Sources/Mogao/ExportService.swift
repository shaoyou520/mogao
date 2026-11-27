import Foundation
import AppKit

enum ExportFormat {
    case txt, markdown
}

enum ExportService {
    static func export(novel: Novel, format: ExportFormat) {
        let panel = NSSavePanel()
        panel.title = "导出小说"
        panel.nameFieldStringValue = "\(novel.title).\(format == .txt ? "txt" : "md")"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let content = format == .txt ? plainText(novel) : markdown(novel)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            let alert = NSAlert()
            alert.messageText = "导出失败"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    private static func plainText(_ novel: Novel) -> String {
        var lines: [String] = []
        lines.append(novel.title)
        if !novel.author.isEmpty { lines.append("作者：\(novel.author)") }
        if !novel.synopsis.isEmpty { lines += ["", novel.synopsis] }

        for volume in novel.volumes {
            lines += ["", "", "【\(volume.title)】"]
            for chapter in novel.chapters(in: volume.id) {
                lines += ["", chapter.title, ""]
                appendChapter(&lines, chapter: chapter, markdown: false)
            }
        }

        let assigned = Set(novel.volumes.map { $0.id })
        let loose = novel.chapters.filter { c in
            guard let vid = c.volumeID else { return true }
            return !assigned.contains(vid)
        }
        if !loose.isEmpty {
            lines += ["", "", "【未分卷】"]
            for chapter in loose {
                lines += ["", chapter.title, ""]
                appendChapter(&lines, chapter: chapter, markdown: false)
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func markdown(_ novel: Novel) -> String {
        var lines: [String] = ["# \(novel.title)", ""]
        if !novel.author.isEmpty { lines += ["> 作者：\(novel.author)", ""] }
        if !novel.genre.isEmpty { lines += ["> 类型：\(novel.genre)", ""] }
        if !novel.synopsis.isEmpty { lines += ["## 简介", "", novel.synopsis, ""] }

        if !novel.characters.isEmpty {
            lines += ["## 人物", ""]
            for c in novel.characters {
                lines.append("- **\(c.name)**\(c.role.isEmpty ? "" : "（\(c.role)）")\(c.summary.isEmpty ? "" : "：\(c.summary)")")
            }
            lines.append("")
        }

        for volume in novel.volumes {
            lines += ["---", "", "## \(volume.title)", ""]
            for chapter in novel.chapters(in: volume.id) {
                lines += ["### \(chapter.title)", ""]
                appendChapter(&lines, chapter: chapter, markdown: true)
            }
        }

        let assigned = Set(novel.volumes.map { $0.id })
        let loose = novel.chapters.filter { c in
            guard let vid = c.volumeID else { return true }
            return !assigned.contains(vid)
        }
        if !loose.isEmpty {
            lines += ["---", "", "## 未分卷", ""]
            for chapter in loose {
                lines += ["### \(chapter.title)", ""]
                appendChapter(&lines, chapter: chapter, markdown: true)
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func appendChapter(_ lines: inout [String], chapter: Chapter, markdown: Bool) {
        if !chapter.content.isEmpty {
            lines += [chapter.content, ""]
        } else if !chapter.outline.isEmpty {
            lines += [markdown ? "*\(chapter.outline)*" : "（大纲）\(chapter.outline)", ""]
        }
    }
}
