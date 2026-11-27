import Foundation

/// OpenAI Chat Completions 兼容客户端。
/// 支持 DeepSeek / OpenAI / 通义 / Moonshot / 本地 Ollama 等任意兼容端点。
enum AIService {

    struct Message: Codable {
        let role: String
        let content: String
    }

    struct ChatRequest: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Double
        let stream: Bool = false
    }

    struct ChatResponse: Decodable {
        let choices: [Choice]
        struct Choice: Decodable {
            let message: Message
        }
    }

    struct APIError: Decodable {
        let error: ErrorDetail?
        struct ErrorDetail: Decodable {
            let message: String?
        }
    }

    enum AIError: LocalizedError {
        case notConfigured
        case invalidURL
        case noContent
        case http(Int, String)
        case network(String)

        var errorDescription: String? {
            switch self {
            case .notConfigured: return "请先在 设置 → AI 助手 中配置服务地址和模型"
            case .invalidURL: return "API 地址无效，请检查 Base URL"
            case .noContent: return "模型未返回任何内容"
            case .http(let code, let msg): return "API 错误 (\(code))：\(msg)"
            case .network(let msg): return "网络错误：\(msg)"
            }
        }
    }

    /// 发送聊天补全请求
    static func complete(
        config: AIConfig,
        systemPrompt: String,
        userPrompt: String
    ) async throws -> String {
        guard config.isConfigured else { throw AIError.notConfigured }

        let endpoint = config.trimmedBaseURL + "/chat/completions"
        guard let url = URL(string: endpoint) else { throw AIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.apiKey.trimmingCharacters(in: .whitespaces).isEmpty {
            request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespaces))", forHTTPHeaderField: "Authorization")
        }
        request.timeoutInterval = config.timeout

        let body = ChatRequest(
            model: config.model.trimmingCharacters(in: .whitespaces),
            messages: [
                Message(role: "system", content: systemPrompt),
                Message(role: "user", content: userPrompt)
            ],
            temperature: config.temperature
        )
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw AIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIError.network("无效响应")
        }

        if !(200...299).contains(http.statusCode) {
            let msg = (try? JSONDecoder().decode(APIError.self, from: data))?.error?.message
                ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw AIError.http(http.statusCode, String(msg.prefix(300)))
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let text = decoded.choices.first?.message.content, !text.isEmpty else {
            throw AIError.noContent
        }
        return text
    }

    /// 连通性测试：发送极短请求
    static func testConnection(config: AIConfig) async throws -> String {
        try await complete(
            config: config,
            systemPrompt: "你是一个连通性测试助手。",
            userPrompt: "只回复两个字：正常"
        )
    }
}
