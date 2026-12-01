import Foundation

/// 离线词条；所有字段来自导入资源，缺失时保持空值。
public struct OfflineDictionaryEntry: Equatable, Sendable {
    public let lemma: String
    public let phonetic: String
    public let partOfSpeech: String
    public let chineseMeanings: [String]
    public let englishMeanings: [String]

    public init(
        lemma: String,
        phonetic: String = "",
        partOfSpeech: String = "",
        chineseMeanings: [String] = [],
        englishMeanings: [String] = []
    ) {
        self.lemma = VocabularyText.normalizeLookup(lemma)
        self.phonetic = phonetic
        self.partOfSpeech = partOfSpeech
        self.chineseMeanings = VocabularyText.stableUnique(chineseMeanings)
        self.englishMeanings = VocabularyText.stableUnique(englishMeanings)
    }
}

/// 只读取显式 bundle 中的本地 JSON；加载和查询均不发起网络请求。
public final class DictionaryService: Sendable {
    private let entries: [String: OfflineDictionaryEntry]

    public var isEmpty: Bool { entries.isEmpty }

    public init(entries: [OfflineDictionaryEntry]) {
        self.entries = Dictionary(uniqueKeysWithValues: entries.map { ($0.lemma, $0) })
    }

    public convenience init(bundle: Bundle) throws {
        let data = try VocabResourceLoader.data(named: "dictionary", extension: "json", bundle: bundle)
        let stored = try JSONDecoder().decode([String: StoredEntry].self, from: data)
        self.init(entries: stored.map { key, value in
            OfflineDictionaryEntry(
                lemma: value.lemma ?? key,
                phonetic: value.phonetic ?? "",
                partOfSpeech: value.partOfSpeech ?? "",
                chineseMeanings: value.chineseMeanings ?? [],
                englishMeanings: value.englishMeanings ?? []
            )
        })
    }

    public func lookup(_ lemma: String) -> OfflineDictionaryEntry? {
        entries[VocabularyText.normalizeLookup(lemma)]
    }
}

private struct StoredEntry: Decodable {
    let lemma: String?
    let phonetic: String?
    let partOfSpeech: String?
    let chineseMeanings: [String]?
    let englishMeanings: [String]?
}
