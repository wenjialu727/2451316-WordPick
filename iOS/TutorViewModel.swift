import Combine
import Foundation

/// 讲句状态机：idle → loading → ready / failed。
/// 只依赖 `TutorService` 协议，不感知在线或离线实现；负责会话标识与最近消息。
@MainActor
final class TutorViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case loading
        case ready(Explanation)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var explanation: Explanation?

    private let service: any TutorService
    private let cache: any ExplanationCache
    private let providerIdentifier: String

    private var conversationId = UUID()
    private var history: [TutorMessage] = []

    private static let historyLimit = 6

    init(
        service: any TutorService,
        cache: any ExplanationCache = InMemoryExplanationCache(),
        providerIdentifier: String = "deepseek"
    ) {
        self.service = service
        self.cache = cache
        self.providerIdentifier = providerIdentifier
    }

    var isLoading: Bool {
        state == .loading
    }

    func explain(sentence: String) async {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isLoading else { return }

        state = .loading
        let key = ExplanationCacheKey(sentence: trimmed, provider: providerIdentifier)

        // 只复用在线讲解；缓存命中不改变来源标记。
        if let cached = await cache.cached(for: key), cached.source == .online {
            explanation = cached
            state = .ready(cached)
            return
        }

        let request = TutorRequest(sentence: trimmed, conversationId: conversationId, history: history)
        do {
            let result = try await service.explain(request)
            appendHistory(question: trimmed, answer: result.semanticReading)
            if result.source == .online {
                await cache.store(result, for: key)
            }
            explanation = result
            state = .ready(result)
        } catch {
            state = .failed(Self.message(for: error))
        }
    }

    func reset() {
        state = .idle
        explanation = nil
        conversationId = UUID()
        history = []
    }

    private func appendHistory(question: String, answer: String) {
        history.append(TutorMessage(role: .user, content: question))
        history.append(TutorMessage(role: .assistant, content: answer))
        if history.count > Self.historyLimit {
            history = Array(history.suffix(Self.historyLimit))
        }
    }

    private static func message(for error: Error) -> String {
        (error as? TutorError)?.errorDescription ?? "讲解失败，请重试"
    }
}
