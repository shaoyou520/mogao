import Foundation

// MARK: - 小说

struct Novel: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = "未命名小说"
    var author: String = ""
    var genre: String = ""
    var synopsis: String = ""
    var chapters: [Chapter] = []
    var volumes: [Volume] = []
    var mindMaps: [MindMap] = []
    var characters: [CharacterProfile] = []
    var settings: [WorldSetting] = []
    var dailyGoal: Int = 2000
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var totalWords: Int {
        chapters.reduce(0) { $0 + $1.wordCount }
    }

    var completedChapters: Int {
        chapters.filter { $0.status == .done }.count
    }

    /// 旧数据迁移：没有卷的存档视为旧版本，补上默认卷与示例脑图
    mutating func migrateIfNeeded() {
        let isLegacy = volumes.isEmpty
        if isLegacy && !chapters.isEmpty {
            let v = Volume(title: "第一卷")
            for i in chapters.indices where chapters[i].volumeID == nil {
                chapters[i].volumeID = v.id
            }
            volumes.append(v)
            if mindMaps.isEmpty {
                mindMaps = [Novel.demoMindMap()]
            }
        }
    }

    static func demoMindMap() -> MindMap {
        let root = MindNode(title: "故事主题", x: 460, y: 320, color: "purple")
        let a = MindNode(title: "开端", x: 760, y: 200, color: "blue")
        let b = MindNode(title: "发展", x: 760, y: 340, color: "orange")
        let c = MindNode(title: "高潮与结局", x: 760, y: 480, color: "green")
        return MindMap(title: "故事主线", nodes: [root, a, b, c], edges: [
            MindEdge(from: root.id, to: a.id),
            MindEdge(from: root.id, to: b.id),
            MindEdge(from: root.id, to: c.id)
        ])
    }

    func chapters(in volumeID: UUID?) -> [Chapter] {
        chapters.filter { $0.volumeID == volumeID }
    }
}

// MARK: - 卷

struct Volume: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = "新卷"
    var createdAt: Date = Date()
}

// MARK: - 章节

enum ChapterStatus: String, Codable, CaseIterable, Identifiable {
    case outline = "大纲"
    case writing = "写作中"
    case done = "已完成"

    var id: String { rawValue }

    var color: String {
        switch self {
        case .outline: return "gray"
        case .writing: return "orange"
        case .done: return "green"
        }
    }
}

struct Chapter: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = "新章节"
    var content: String = ""
    var outline: String = ""
    var status: ChapterStatus = .outline
    var volumeID: UUID? = nil
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var wordCount: Int { WordCounter.count(content) }
}

// MARK: - 脑图

struct MindMap: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = "新脑图"
    var nodes: [MindNode] = []
    var edges: [MindEdge] = []
    var createdAt: Date = Date()
}

struct MindNode: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = "新节点"
    var note: String = ""
    var x: Double = 0
    var y: Double = 0
    var color: String = "blue"

    var tint: String { color }
}

struct MindEdge: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var from: UUID
    var to: UUID
}

// MARK: - 人物

struct CharacterProfile: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var role: String = ""
    var summary: String = ""
    var detail: String = ""
}

// MARK: - 设定

struct WorldSetting: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String = ""
    var content: String = ""
}

// MARK: - 库（所有小说）

struct Library: Codable {
    var novels: [Novel] = []
    var lastOpenedNovelID: UUID? = nil
    var lastOpenedChapterID: UUID? = nil
}
