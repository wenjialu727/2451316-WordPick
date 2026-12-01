import Foundation

/// 供应商无关的讲句契约；在线实现与离线兜底实现可互换，UI 只依赖该协议。
public protocol TutorService: Sendable {
    func explain(_ request: TutorRequest) async throws -> Explanation
}

/// 会话中的一条消息；C4 只在内存中保留，不持久化。
public struct TutorMessage: Equatable, Sendable {
    public enum Role: String, Equatable, Sendable {
        case user
        case assistant
    }

    public let role: Role
    public let content: String

    public init(role: Role, content: String) {
        self.role = role
        self.content = content
    }
}

/// 一次讲解请求：当前句 + 会话标识 + 有限历史。
public struct TutorRequest: Equatable, Sendable {
    public let sentence: String
    public let conversationId: UUID
    public let history: [TutorMessage]

    public init(sentence: String, conversationId: UUID, history: [TutorMessage] = []) {
        self.sentence = sentence
        self.conversationId = conversationId
        self.history = history
    }
}

/// 讲解来源；UI 必须据此区分「在线讲解」与「离线降级」。
public enum ExplanationSource: String, Equatable, Sendable {
    case online
    case offlineFallback
}

/// 一条语法结构要点。
public struct GrammarPoint: Equatable, Sendable {
    public let title: String
    public let detail: String

    public init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }
}

/// 句中难词；`band` 只来自既有词表分级，无法核验时保持 nil，不推断。
public struct DifficultWord: Equatable, Sendable {
    public let word: String
    public let meaning: String
    public let phonetic: String
    public let partOfSpeech: String
    public let band: WordBand?

    public init(
        word: String,
        meaning: String,
        phonetic: String = "",
        partOfSpeech: String = "",
        band: WordBand? = nil
    ) {
        self.word = word
        self.meaning = meaning
        self.phonetic = phonetic
        self.partOfSpeech = partOfSpeech
        self.band = band
    }
}

/// 结构化讲解结果；在线与离线实现产出同一形状。
public struct Explanation: Equatable, Sendable {
    public let conversationId: UUID
    public let grammarPoints: [GrammarPoint]
    public let semanticReading: String
    public let difficultWords: [DifficultWord]
    public let source: ExplanationSource

    public init(
        conversationId: UUID,
        grammarPoints: [GrammarPoint] = [],
        semanticReading: String = "",
        difficultWords: [DifficultWord] = [],
        source: ExplanationSource
    ) {
        self.conversationId = conversationId
        self.grammarPoints = grammarPoints
        self.semanticReading = semanticReading
        self.difficultWords = difficultWords
        self.source = source
    }
}

/// 可区分的讲句失败；错误描述不得包含 API key 或完整请求 / 响应体。
public enum TutorError: Error, Equatable, Sendable {
    case missingAPIKey
    case transport
    case timeout
    case httpStatus(Int)
    case decoding
    case emptyCompletion
}

extension TutorError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "未配置讲解服务密钥"
        case .transport:
            return "网络请求失败"
        case .timeout:
            return "网络请求超时"
        case .httpStatus(let code):
            return "讲解服务返回异常状态 \(code)"
        case .decoding:
            return "讲解内容无法解析"
        case .emptyCompletion:
            return "讲解服务返回空内容"
        }
    }
}
