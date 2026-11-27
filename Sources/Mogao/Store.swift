import Foundation
import SwiftUI

/// 本地数据存储：Library 持久化到 ~/Library/Application Support/墨稿/library.json
/// 采用自动保存（防抖）策略，编辑时不阻塞主线程。
@MainActor
final class Store: ObservableObject {
    @Published var library: Library = Library()
    @Published var saveState: SaveState = .saved

    enum SaveState {
        case saved, saving, error(String)
    }

    private let fileURL: URL
    private var saveTask: Task<Void, Never>?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("墨稿", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("library.json")
        load()
        if library.novels.isEmpty {
            library.novels.append(Self.sampleNovel())
            saveNow()
        }
    }

    // MARK: 读写

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            var decoded = try JSONDecoder().decode(Library.self, from: data)
            // 兼容旧版本存档：为没有分卷的小说补上默认卷
            for i in decoded.novels.indices {
                decoded.novels[i].migrateIfNeeded()
            }
            self.library = decoded
        } catch {
            print("读取失败: \(error)")
        }
    }

    /// 防抖自动保存：连续编辑时合并为一次写入
    func scheduleSave() {
        saveState = .saving
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000) // 0.6s
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        do {
            let lib = library
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(lib)
            try data.write(to: fileURL, options: .atomic)
            saveState = .saved
        } catch {
            saveState = .error(error.localizedDescription)
        }
    }

    // MARK: 小说操作

    func createNovel(title: String = "未命名小说") -> Novel {
        var novel = Novel()
        novel.title = title
        novel.chapters = [Chapter()]
        library.novels.append(novel)
        saveNow()
        return novel
    }

    /// 批量添加小说（用于文件导入）
    func addNovels(_ novels: [Novel]) {
        library.novels.append(contentsOf: novels)
        saveNow()
    }

    func deleteNovel(_ id: UUID) {
        library.novels.removeAll { $0.id == id }
        saveNow()
    }

    func updateNovel(_ novel: Novel) {
        guard let idx = library.novels.firstIndex(where: { $0.id == novel.id }) else { return }
        var n = novel
        n.updatedAt = Date()
        library.novels[idx] = n
        scheduleSave()
    }

    // MARK: 示例数据

    static func sampleNovel() -> Novel {
        var n = Novel()
        n.title = "星海拾遗"
        n.author = "作者"
        n.genre = "科幻 · 长篇"
        n.synopsis = "在人类迁徙至星海的第三个世纪，一名档案修复师在废弃空间站中发现了一段被抹除的历史，从此踏上追寻真相的旅程。"
        n.dailyGoal = 2000

        let v1 = Volume(title: "第一卷 · 遗迹之声")
        let v2 = Volume(title: "第二卷 · 星海迷踪")

        let c1 = Chapter(title: "第一章 尘封的信标",
                         content: "空间站的走廊里弥漫着金属与尘埃的味道。\n\n林深打开手电，光柱扫过锈迹斑斑的舱壁，在黑暗中划出一道苍白的痕迹。这里已经沉寂了整整两百年。\n\n他在主控台前停下，指尖拂过覆盖着薄灰的键盘。屏幕突然亮起，一行幽绿色的文字缓缓浮现——那是两年前就该消失的信号。",
                         outline: "主角林深抵达废弃空间站，发现异常信号源。",
                         status: .done,
                         volumeID: v1.id)
        let c2 = Chapter(title: "第二章 被抹除的年份",
                         content: "数据核心的残片在修复台上泛着幽蓝的光。\n\n那是一段不该存在的记录——官方史书中，这一年根本从未发生过任何事。",
                         outline: "修复数据核心，发现历史被篡改的线索。",
                         status: .writing,
                         volumeID: v1.id)
        let c3 = Chapter(title: "第三章 远方的呼唤", outline: "神秘信号引导主角走向星海深处。", status: .outline, volumeID: v2.id)
        n.volumes = [v1, v2]
        n.chapters = [c1, c2, c3]

        // 示例脑图：故事主线
        let root = MindNode(title: "星海拾遗 · 主线", x: 460, y: 320, color: "purple")
        let a = MindNode(title: "开端：发现信号", note: "废弃空间站", x: 760, y: 180, color: "blue")
        let b = MindNode(title: "发展：历史篡改", note: "档案局秘密", x: 760, y: 320, color: "orange")
        let c = MindNode(title: "高潮：星海真相", note: "文明存续的抉择", x: 760, y: 460, color: "green")
        let a1 = MindNode(title: "林深登场", x: 1080, y: 140, color: "blue")
        let b1 = MindNode(title: "苏黎协助", x: 1080, y: 320, color: "orange")
        n.mindMaps = [MindMap(title: "故事主线", nodes: [root, a, b, c, a1, b1], edges: [
            MindEdge(from: root.id, to: a.id),
            MindEdge(from: root.id, to: b.id),
            MindEdge(from: root.id, to: c.id),
            MindEdge(from: a.id, to: a1.id),
            MindEdge(from: b.id, to: b1.id)
        ])]

        n.characters = [
            CharacterProfile(name: "林深", role: "主角 · 档案修复师", summary: "沉静执着，擅长破译古老数据。", detail: "三十岁，入职档案局十二年。"),
            CharacterProfile(name: "苏黎", role: "配角 · 领航员", summary: "神秘莫测的星航老手。", detail: "掌握许多不被记录的航线。")
        ]
        n.settings = [
            WorldSetting(title: "星海纪元", content: "人类于公元 2180 年开始大规模星际迁徙，史称星海纪元。"),
            WorldSetting(title: "档案局", content: "负责保管与修复旧地球文明数据的机构，权力庞大而隐秘。")
        ]
        return n
    }
}
