import Foundation

/// 讲解缓存键：句内容稳定指纹 + 供应商标识。
/// 指纹用 FNV-1a，避免 `Hashable` 的随机种子导致跨进程不可复现。
/// `sentence` 只用于落盘实现记录原文供人工核对，不参与相等性与哈希。
public struct ExplanationCacheKey: Hashable, Sendable {
    public let sentenceFingerprint: String
    public let provider: String
    public let sentence: String?

    public init(sentence: String, provider: String) {
        self.sentenceFingerprint = Self.fingerprint(of: sentence)
        self.provider = provider
        self.sentence = sentence
    }

    public static func == (lhs: ExplanationCacheKey, rhs: ExplanationCacheKey) -> Bool {
        lhs.sentenceFingerprint == rhs.sentenceFingerprint && lhs.provider == rhs.provider
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(sentenceFingerprint)
        hasher.combine(provider)
    }

    static func fingerprint(of text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(hash, radix: 16)
    }
}

/// 讲解缓存接缝；本变更只提供内存实现，磁盘实现留给后续演示闭环。
public protocol ExplanationCache: Sendable {
    func cached(for key: ExplanationCacheKey) async -> Explanation?
    func store(_ explanation: Explanation, for key: ExplanationCacheKey) async
}

/// 进程内缓存；随应用退出失效，不写磁盘。
public actor InMemoryExplanationCache: ExplanationCache {
    private var storage: [ExplanationCacheKey: Explanation] = [:]

    public init() {}

    public func cached(for key: ExplanationCacheKey) -> Explanation? {
        storage[key]
    }

    public func store(_ explanation: Explanation, for key: ExplanationCacheKey) {
        storage[key] = explanation
    }
}
