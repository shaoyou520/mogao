import Foundation

// MARK: - AI 服务配置

struct AIConfig: Codable {
    var baseURL: String = "https://api.openai.com/v1"
    var apiKey: String = ""
    var model: String = "gpt-4o-mini"
    var temperature: Double = 0.8
    var timeout: Double = 60
    /// 是否把整章正文作为上下文一并发送
    var sendFullContext: Bool = true

    var trimmedBaseURL: String {
        baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    var isConfigured: Bool {
        !trimmedBaseURL.isEmpty && !model.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

/// 常用服务商预设，一键填充 Base URL 与模型名
struct ServicePreset: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let baseURL: String
    let model: String
    let needsKey: Bool
    let note: String

    static let all: [ServicePreset] = [
        ServicePreset(name: "OpenAI", baseURL: "https://api.openai.com/v1",
                      model: "gpt-4o-mini", needsKey: true, note: "需要 OpenAI API Key"),
        ServicePreset(name: "DeepSeek", baseURL: "https://api.deepseek.com/v1",
                      model: "deepseek-chat", needsKey: true, note: "性价比高，中文写作表现好"),
        ServicePreset(name: "通义千问", baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
                      model: "qwen-plus", needsKey: true, note: "阿里云百炼，OpenAI 兼容模式"),
        ServicePreset(name: "Kimi", baseURL: "https://api.moonshot.cn/v1",
                      model: "moonshot-v1-8k", needsKey: true, note: "月之暗面，长文本友好"),
        ServicePreset(name: "本地 Ollama", baseURL: "http://localhost:11434/v1",
                      model: "qwen2.5:7b", needsKey: false, note: "完全离线，API Key 留空")
    ]
}

// MARK: - 提示词模板

struct PromptTemplate: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var icon: String
    /// system 提示词，可含占位符
    var systemPrompt: String
    /// user 提示词模板，可含占位符
    var userPrompt: String
    /// 该模板需要的上下文
    var needsSelection: Bool = false
    var isBuiltIn: Bool = false

    static let builtIns: [PromptTemplate] = [
        PromptTemplate(
            name: "续写正文",
            icon: "pencil.and.outline",
            systemPrompt: "你是一位资深小说家，擅长细腻的叙事与人物刻画。请续写用户提供的正文，保持原有的人称、语气、风格和节奏，不要重复已有内容，直接输出续写文字，不要任何解释。",
            userPrompt: "小说《{书名}》第{章节}的正文如下：\n\n{正文}\n\n请从结尾处自然续写 300 字左右。",
            needsSelection: false,
            isBuiltIn: true
        ),
        PromptTemplate(
            name: "润色改写",
            icon: "wand.and.stars",
            systemPrompt: "你是一位文字编辑。请润色用户提供的文字，改善措辞、节奏与画面感，但严格保留原意、事实和人物设定。只输出润色后的文字，不要解释。",
            userPrompt: "请润色以下文字（出自小说《{书名}》）：\n\n{正文}",
            needsSelection: true,
            isBuiltIn: true
        ),
        PromptTemplate(
            name: "起名 / 灵感",
            icon: "lightbulb",
            systemPrompt: "你是一位富有创意的小说设定顾问。请给出贴合题材、富有质感的中文名称或设定建议，每条附带一句简短说明。",
            userPrompt: "小说《{书名}》的题材是「{类型}」，简介：{简介}\n\n请围绕需求「{正文}」给出 8 条建议，每条一行。若正文为空，则给出人物名建议。",
            needsSelection: false,
            isBuiltIn: true
        ),
        PromptTemplate(
            name: "生成大纲",
            icon: "list.bullet.indent",
            systemPrompt: "你是一位擅长搭建故事结构的小说策划。请输出结构清晰、可执行的中文大纲，使用有序列表，每条一句话说明核心事件与人物动机。只输出大纲，不要解释。",
            userPrompt: "请为小说《{书名}》生成章节大纲。\n题材：{类型}\n简介：{简介}\n已有章节：{章节}\n\n附加要求：{正文}",
            needsSelection: false,
            isBuiltIn: true
        )
    ]

    /// 支持的占位符
    static let placeholders: [(key: String, desc: String)] = [
        ("{书名}", "当前小说标题"),
        ("{章节}", "当前章节标题"),
        ("{正文}", "选中文字；未选中时为当前章节正文"),
        ("{类型}", "小说题材 / 标签"),
        ("{简介}", "小说简介")
    ]

    func resolvedSystem(context: PromptContext) -> String {
        substitute(systemPrompt, context: context)
    }

    func resolvedUser(context: PromptContext) -> String {
        substitute(userPrompt, context: context)
    }

    private func substitute(_ text: String, context: PromptContext) -> String {
        var result = text
        result = result.replacingOccurrences(of: "{书名}", with: context.bookTitle)
        result = result.replacingOccurrences(of: "{章节}", with: context.chapterTitle)
        result = result.replacingOccurrences(of: "{正文}", with: context.body)
        result = result.replacingOccurrences(of: "{类型}", with: context.genre)
        result = result.replacingOccurrences(of: "{简介}", with: context.synopsis)
        return result
    }
}

struct PromptContext {
    var bookTitle: String = ""
    var chapterTitle: String = ""
    var body: String = ""
    var genre: String = ""
    var synopsis: String = ""
}

// MARK: - AI 配置存储（独立文件）

final class AIConfigStore: ObservableObject {
    @Published var config: AIConfig { didSet { save() } }
    @Published var templates: [PromptTemplate] { didSet { save() } }

    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("墨稿", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("ai_config.json")

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(AIConfigBundle.self, from: data) {
            self.config = decoded.config
            self.templates = decoded.templates.isEmpty ? PromptTemplate.builtIns : decoded.templates
        } else {
            self.config = AIConfig()
            self.templates = PromptTemplate.builtIns
            save()
        }
    }

    private struct AIConfigBundle: Codable {
        var config: AIConfig
        var templates: [PromptTemplate]
    }

    func save() {
        let bundle = AIConfigBundle(config: config, templates: templates)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(bundle) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func resetTemplates() {
        templates = PromptTemplate.builtIns
    }
}
