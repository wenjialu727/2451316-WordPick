import Foundation

/// 讲解缓存的磁盘实现：单文件 JSON + 原子替换。
///
/// - 只缓存 `source == .online` 的结果；离线结果可由 `DictionaryService` 即时重算，
///   缓存它会让后续读取把离线结果误标成历史在线结果。
/// - 文件缺失 / 内容损坏 / 版本不匹配一律视为空缓存，且写入失败不向调用方抛错：
///   缓存是可选优化，磁盘异常只能导致「少一次命中」，不能导致「讲不了」。
public actor DiskExplanationCache: ExplanationCache {
    /// 存储格式版本；不匹配时整体视为空缓存，避免旧结构被误读。
    public static let currentVersion = 1
    static let fileName = "explanations.json"

    private let directory: URL
    private let fileManager: FileManager
    private let fileURL: URL

    /// - Parameter directory: 缓存目录；`nil` 时使用 `cachesDirectory/WordPickExplanationCache`。
    ///   注入目录便于测试使用临时目录。
    public init(directory: URL? = nil, fileManager: FileManager = .default) {
        let resolvedDirectory: URL
        if let directory {
            resolvedDirectory = directory
        } else if let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            resolvedDirectory = caches.appendingPathComponent("WordPickExplanationCache", isDirectory: true)
        } else {
            resolvedDirectory = fileManager.temporaryDirectory
                .appendingPathComponent("WordPickExplanationCache", isDirectory: true)
        }
        self.directory = resolvedDirectory
        self.fileManager = fileManager
        self.fileURL = resolvedDirectory.appendingPathComponent(Self.fileName)
    }

    // MARK: - ExplanationCache

    public func cached(for key: ExplanationCacheKey) -> Explanation? {
        readSnapshot().entries[Self.storageKey(for: key)]?.explanation
    }

    public func store(_ explanation: Explanation, for key: ExplanationCacheKey) {
        guard explanation.source == .online else { return }
        var snapshot = readSnapshot()
        snapshot.entries[Self.storageKey(for: key)] = StoredEntry(
            explanation: explanation,
            sentence: key.sentence ?? "",
            provider: key.provider,
            capturedAt: Date()
        )
        write(snapshot)
    }

    // MARK: - 存储

    private static func storageKey(for key: ExplanationCacheKey) -> String {
        "\(key.provider)|\(key.sentenceFingerprint)"
    }

    private func readSnapshot() -> Snapshot {
        guard let data = try? Data(contentsOf: fileURL) else { return Snapshot() }
        guard let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return Snapshot()
        }
        guard decoded.version == Self.currentVersion else { return Snapshot() }
        return decoded
    }

    private func write(_ snapshot: Snapshot) {
        var temporaryURL: URL?
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(snapshot)
            let temporary = directory.appendingPathComponent("explanations-\(UUID().uuidString).tmp")
            temporaryURL = temporary
            try data.write(to: temporary, options: .atomic)
            if fileManager.fileExists(atPath: fileURL.path) {
                _ = try fileManager.replaceItemAt(fileURL, withItemAt: temporary)
            } else {
                try fileManager.moveItem(at: temporary, to: fileURL)
            }
        } catch {
            // 缓存是可选优化：写入失败只丢一次命中机会，不影响讲解流程。
            if let temporaryURL {
                try? fileManager.removeItem(at: temporaryURL)
            }
        }
    }

    // MARK: - 结构

    private struct Snapshot: Codable {
        var version: Int = DiskExplanationCache.currentVersion
        var entries: [String: StoredEntry] = [:]
    }

    private struct StoredEntry: Codable {
        let conversationId: UUID
        let grammarPoints: [GrammarPointRecord]
        let semanticReading: String
        let difficultWords: [DifficultWordRecord]
        let source: String
        /// 句子原文，仅供人工核对；读取不依赖它。
        let sentence: String
        let provider: String
        let capturedAt: Date

        init(explanation: Explanation, sentence: String, provider: String, capturedAt: Date) {
            self.conversationId = explanation.conversationId
            self.grammarPoints = explanation.grammarPoints.map(GrammarPointRecord.init)
            self.semanticReading = explanation.semanticReading
            self.difficultWords = explanation.difficultWords.map(DifficultWordRecord.init)
            self.source = explanation.source.rawValue
            self.sentence = sentence
            self.provider = provider
            self.capturedAt = capturedAt
        }

        var explanation: Explanation? {
            guard ExplanationSource(rawValue: source) == .online else { return nil }
            return Explanation(
                conversationId: conversationId,
                grammarPoints: grammarPoints.map(\.grammarPoint),
                semanticReading: semanticReading,
                difficultWords: difficultWords.map(\.difficultWord),
                source: .online
            )
        }
    }

    private struct GrammarPointRecord: Codable {
        let title: String
        let detail: String

        init(_ point: GrammarPoint) {
            self.title = point.title
            self.detail = point.detail
        }

        var grammarPoint: GrammarPoint {
            GrammarPoint(title: title, detail: detail)
        }
    }

    private struct DifficultWordRecord: Codable {
        let word: String
        let meaning: String
        let phonetic: String
        let partOfSpeech: String
        let band: String?

        init(_ word: DifficultWord) {
            self.word = word.word
            self.meaning = word.meaning
            self.phonetic = word.phonetic
            self.partOfSpeech = word.partOfSpeech
            self.band = word.band?.rawValue
        }

        var difficultWord: DifficultWord {
            DifficultWord(
                word: word,
                meaning: meaning,
                phonetic: phonetic,
                partOfSpeech: partOfSpeech,
                band: band.flatMap(WordBand.init(rawValue:))
            )
        }
    }
}
