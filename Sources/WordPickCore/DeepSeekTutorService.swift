import Foundation

/// DeepSeek（OpenAI 兼容 chat completions）讲解实现。
/// 非流式、20 秒超时、不自动重试；模型回复必须是约定 JSON，否则按解析失败降级。
public struct DeepSeekTutorService: TutorService {
    public static let endpoint = URL(string: "https://api.deepseek.com/v1/chat/completions")!
    public static let model = "deepseek-chat"
    public static let timeout: TimeInterval = 20

    static let systemPrompt = """
    你是英语长难句讲解助手。只输出一个 JSON 对象，不要输出任何解释文字、不要使用代码块标记。
    JSON 结构为：{"grammarPoints":[{"title":"...","detail":"..."}],"semanticReading":"...","difficultWords":[{"word":"...","meaning":"...","phonetic":"...","partOfSpeech":"..."}]}
    要求：grammarPoints 最多 3 条；difficultWords 只列句中真实出现的词；不得编造音标、词频或考试等级，不确定的字段输出空字符串。
    """

    private let apiKey: String
    private let transport: any TutorTransport

    public init(apiKey: String, transport: any TutorTransport = URLSessionTutorTransport()) {
        self.apiKey = apiKey
        self.transport = transport
    }

    public func explain(_ request: TutorRequest) async throws -> Explanation {
        guard !apiKey.isEmpty else { throw TutorError.missingAPIKey }

        let body = ChatRequest(
            model: Self.model,
            stream: false,
            messages: Self.messages(for: request)
        )
        var urlRequest = URLRequest(url: Self.endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = Self.timeout
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, http) = try await transport.send(urlRequest)
        guard (200..<300).contains(http.statusCode) else {
            throw TutorError.httpStatus(http.statusCode)
        }

        guard let completion = try? JSONDecoder().decode(ChatResponse.self, from: data) else {
            throw TutorError.decoding
        }
        guard let content = completion.choices.first?.message.content else {
            throw TutorError.emptyCompletion
        }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TutorError.emptyCompletion }

        guard let payloadData = Self.unfenced(trimmed).data(using: .utf8),
              let payload = try? JSONDecoder().decode(ExplanationPayload.self, from: payloadData) else {
            throw TutorError.decoding
        }

        return Explanation(
            conversationId: request.conversationId,
            grammarPoints: payload.grammarPoints.map { GrammarPoint(title: $0.title, detail: $0.detail) },
            semanticReading: payload.semanticReading,
            difficultWords: payload.difficultWords.map {
                // band 不采信模型输出，留空由上层按需补充。
                DifficultWord(
                    word: $0.word,
                    meaning: $0.meaning,
                    phonetic: $0.phonetic ?? "",
                    partOfSpeech: $0.partOfSpeech ?? ""
                )
            },
            source: .online
        )
    }

    private static func messages(for request: TutorRequest) -> [ChatMessage] {
        var messages = [ChatMessage(role: "system", content: systemPrompt)]
        messages.append(contentsOf: request.history.map {
            ChatMessage(role: $0.role.rawValue, content: $0.content)
        })
        messages.append(ChatMessage(role: "user", content: "请讲解这句话：\(request.sentence)"))
        return messages
    }

    /// 模型偶尔仍会包一层 ```json 代码块，解析前去掉围栏。
    private static func unfenced(_ text: String) -> String {
        var value = text
        if value.hasPrefix("```") {
            if let firstNewline = value.firstIndex(of: "\n") {
                value = String(value[value.index(after: firstNewline)...])
            }
            if let fence = value.range(of: "```", options: .backwards) {
                value = String(value[value.startIndex..<fence.lowerBound])
            }
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - 线上报文

private struct ChatRequest: Encodable {
    let model: String
    let stream: Bool
    let messages: [ChatMessage]
}

private struct ChatMessage: Codable {
    let role: String
    let content: String
}

private struct ChatResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: ChatMessage
    }
}

private struct ExplanationPayload: Decodable {
    let grammarPoints: [GrammarPointPayload]
    let semanticReading: String
    let difficultWords: [DifficultWordPayload]

    struct GrammarPointPayload: Decodable {
        let title: String
        let detail: String
    }

    struct DifficultWordPayload: Decodable {
        let word: String
        let meaning: String
        let phonetic: String?
        let partOfSpeech: String?
    }
}
