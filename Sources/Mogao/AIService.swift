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
        let stream: Bool
    }

    struct ChatResponse: Decodable {
        let choices: [Choice]
        struct Choice: Decodable {
            let message: Message
        }
    }

    /// SSE 流式返回块（OpenAI / vLLM 兼容）
    struct StreamResponse: Decodable {
        let choices: [StreamChoice]
        struct StreamChoice: Decodable {
            let delta: Delta
            struct Delta: Decodable {
                let content: String?
            }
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

        let endpoints = Self.candidateEndpoints(base: config.trimmedBaseURL)
        let request = Self.baseRequest(config: config)
        let bodyData = try Self.encodeBody(
            config: config, systemPrompt: systemPrompt, userPrompt: userPrompt, stream: false
        )

        var finalData: Data?
        var finalStatus = 0

        for endpoint in endpoints {
            guard let url = URL(string: endpoint) else { continue }
            var req = request
            req.url = url
            req.httpBody = bodyData

            let data: Data
            let response: URLResponse
            do {
                (data, response) = try await URLSession.shared.data(for: req)
            } catch {
                throw AIError.network(Self.describeNetworkError(error, endpoint: endpoint))
            }
            guard let http = response as? HTTPURLResponse else {
                throw AIError.network("无效响应")
            }

            // 404 说明路径不对，尝试下一个候选端点
            if http.statusCode == 404 && endpoint != endpoints.last { continue }

            finalData = data
            finalStatus = http.statusCode
            break
        }

        guard let data = finalData else {
            throw AIError.http(404, "接口路径不存在。请检查 Base URL 是否应以 /v1 结尾")
        }
        if !(200...299).contains(finalStatus) {
            let msg = (try? JSONDecoder().decode(APIError.self, from: data))?.error?.message
                ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw AIError.http(finalStatus, String(msg.prefix(300)))
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let text = decoded.choices.first?.message.content, !text.isEmpty else {
            throw AIError.noContent
        }
        return text
    }

    // MARK: - 流式输出（SSE）

    /// 流式聊天补全：逐块回调增量文本，返回完整文本。
    /// - Parameter onChunk: 每收到一段文本就调用一次（主线程）。
    static func streamComplete(
        config: AIConfig,
        systemPrompt: String,
        userPrompt: String,
        onChunk: @escaping (String) -> Void
    ) async throws -> String {
        guard config.isConfigured else { throw AIError.notConfigured }

        let endpoints = Self.candidateEndpoints(base: config.trimmedBaseURL)
        var request = Self.baseRequest(config: config)
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        let bodyData = try Self.encodeBody(
            config: config, systemPrompt: systemPrompt, userPrompt: userPrompt, stream: true
        )

        var fullText = ""
        var lastStatus = 0
        var lastErrorData: Data?

        for endpoint in endpoints {
            guard let url = URL(string: endpoint) else { continue }
            var req = request
            req.url = url
            req.httpBody = bodyData

            do {
                let (bytes, response) = try await URLSession.shared.bytes(for: req)
                guard let http = response as? HTTPURLResponse else {
                    throw AIError.network("无效响应")
                }
                // 404 尝试下一个候选端点
                if http.statusCode == 404 && endpoint != endpoints.last {
                    for try await _ in bytes { }  // 排空连接
                    continue
                }
                if !(200...299).contains(http.statusCode) {
                    var err = Data()
                    for try await byte in bytes { err.append(byte) }
                    lastStatus = http.statusCode
                    lastErrorData = err
                    break
                }

                fullText = ""
                let decoder = JSONDecoder()
                for try await line in bytes.lines {
                    guard line.hasPrefix("data:") else { continue }
                    let payload = String(line.dropFirst(5))
                        .trimmingCharacters(in: .whitespaces)
                    if payload == "[DONE]" { break }
                    guard let data = payload.data(using: .utf8),
                          let chunk = try? decoder.decode(StreamResponse.self, from: data),
                          let delta = chunk.choices.first?.delta.content,
                          !delta.isEmpty else { continue }
                    fullText += delta
                    await MainActor.run { onChunk(delta) }
                }
                break
            } catch let err as AIError {
                throw err
            } catch {
                throw AIError.network(Self.describeNetworkError(error, endpoint: endpoint))
            }
        }

        if let data = lastErrorData {
            let msg = (try? JSONDecoder().decode(APIError.self, from: data))?.error?.message
                ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw AIError.http(lastStatus, String(msg.prefix(300)))
        }
        guard !fullText.isEmpty else { throw AIError.noContent }
        return fullText
    }

    // MARK: - 共用辅助

    /// 候选端点：优先用户所填路径；若未含 /v1 再回退 /v1/chat/completions
    private static func candidateEndpoints(base: String) -> [String] {
        var endpoints = [base + "/chat/completions"]
        if !base.hasSuffix("/v1") { endpoints.append(base + "/v1/chat/completions") }
        return endpoints
    }

    private static func baseRequest(config: AIConfig) -> URLRequest {
        var request = URLRequest(url: URL(string: config.trimmedBaseURL)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.apiKey.trimmingCharacters(in: .whitespaces).isEmpty {
            request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespaces))", forHTTPHeaderField: "Authorization")
        }
        request.timeoutInterval = config.timeout
        return request
    }

    private static func encodeBody(
        config: AIConfig, systemPrompt: String, userPrompt: String, stream: Bool
    ) throws -> Data {
        let body = ChatRequest(
            model: config.model.trimmingCharacters(in: .whitespaces),
            messages: [
                Message(role: "system", content: systemPrompt),
                Message(role: "user", content: userPrompt)
            ],
            temperature: config.temperature,
            stream: stream
        )
        return try JSONEncoder().encode(body)
    }

    /// 把系统网络错误翻译成可操作的提示
    private static func describeNetworkError(_ error: Error, endpoint: String) -> String {
        let ns = error as NSError
        let host = URL(string: endpoint)?.host ?? "目标地址"
        switch ns.code {
        case -1022: // NSURLErrorAppTransportSecurityRequiresSecureConnection
            return "系统安全策略拦截了明文 HTTP 请求（ATS）。请确认使用最新版应用，或改用 HTTPS。（错误码 -1022）"
        case -1009, -1004: // NotConnectedToInternet / CannotConnectToHost
            return "无法连接 \(host)。请确认服务已启动、IP 与端口正确、设备在同一局域网，且防火墙未拦截。（错误码 \(ns.code)）"
        case -1001: // TimedOut
            return "连接 \(host) 超时。请检查服务是否响应、地址是否正确。（错误码 -1001）"
        default:
            return "\(error.localizedDescription)（错误码 \(ns.code)）"
        }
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
