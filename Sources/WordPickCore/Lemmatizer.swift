import Foundation

/// 同步词形还原契约；平台实现与规则实现均可注入下游服务。
/// 继承 `Sendable` 使 existential 可在跨 actor 边界与 static 常量中安全持有。
public protocol Lemmatizer: Sendable {
    func lemma(for surfaceForm: String) -> String
}

/// 固定顺序：来源映射 → 直接命中 → 可选平台结果 → 规则候选 → 归一化原词。
public struct RuleLemmatizer: Lemmatizer {
    public let vocabulary: VocabularyIndex
    private let platform: (any Lemmatizer)?

    public init(vocabulary: VocabularyIndex, platform: (any Lemmatizer)? = nil) {
        self.vocabulary = vocabulary
        self.platform = platform
    }

    public func lemma(for surfaceForm: String) -> String {
        let normalized = VocabularyText.normalize(surfaceForm)
        guard !normalized.isEmpty else { return "" }

        if let mapped = vocabulary.sourceLemma(for: normalized), vocabulary.contains(mapped) {
            return mapped
        }
        if vocabulary.contains(normalized) {
            return normalized
        }
        if let platform {
            let candidate = VocabularyText.normalize(platform.lemma(for: normalized))
            if !candidate.isEmpty, vocabulary.contains(candidate) {
                return candidate
            }
        }
        for candidate in Self.ruleCandidates(for: normalized) where vocabulary.contains(candidate) {
            return candidate
        }
        return normalized
    }

    /// 候选顺序是行为契约；任何候选仍须通过词表验证。
    static func ruleCandidates(for word: String) -> [String] {
        var candidates: [String] = []
        if word.hasSuffix("ies"), word.count > 3 {
            candidates.append(String(word.dropLast(3)) + "y")
        }
        if word.hasSuffix("es"), word.count > 2 {
            candidates.append(String(word.dropLast(2)))
        }
        if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 1 {
            candidates.append(String(word.dropLast()))
        }
        if word.hasSuffix("ed"), word.count > 2 {
            appendPastCandidates(from: String(word.dropLast(2)), to: &candidates)
        }
        if word.hasSuffix("ing"), word.count > 3 {
            appendPastCandidates(from: String(word.dropLast(3)), to: &candidates)
        }
        return stableUnique(candidates)
    }

    private static func appendPastCandidates(from base: String, to candidates: inout [String]) {
        candidates.append(base)
        if base.count > 1, let last = base.last, isASCIIconsonant(last), base.dropLast().last == last {
            candidates.append(String(base.dropLast()))
        }
        candidates.append(base + "e")
    }

    private static func isASCIIconsonant(_ character: Character) -> Bool {
        guard character.isASCII, character.isLetter else { return false }
        return !"aeiou".contains(character)
    }

    private static func stableUnique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }
}
