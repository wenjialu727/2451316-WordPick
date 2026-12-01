import Foundation

/// 结果页「加入生词本」的纯逻辑：从选中句的标注词生成待写入条目。
/// 只做选拔与去重，不写仓库、不依赖 UI。
public struct WordBookIntake: Sendable {
    private let dictionary: DictionaryService?

    public init(dictionary: DictionaryService? = nil) {
        self.dictionary = dictionary
    }

    /// - Parameters:
    ///   - markedTokens: 整页标注结果
    ///   - sentenceTokenIndices: 选中句包含的 token 索引
    ///   - existingLemmas: 生词本已有的 lemma，用于跳过重复
    ///   - now: 注入时间，便于测试
    public func entries(
        from markedTokens: [MarkedWordToken],
        sentenceTokenIndices: [Int],
        existingLemmas: Set<String>,
        now: Date = Date()
    ) -> [WordEntry] {
        var seen = existingLemmas
        var result: [WordEntry] = []

        for index in sentenceTokenIndices {
            guard markedTokens.indices.contains(index) else { continue }
            let marked = markedTokens[index]
            guard marked.isNewWord else { continue }
            guard !marked.lemma.isEmpty, seen.insert(marked.lemma).inserted else { continue }

            // 音标与释义只取自离线词典；缺失时留空，不编造。
            let lookup = dictionary?.lookup(marked.lemma)
            result.append(
                WordEntry(
                    lemma: marked.lemma,
                    surfaceForm: marked.text,
                    band: marked.band,
                    phonetic: lookup?.phonetic ?? "",
                    meanings: lookup?.chineseMeanings ?? [],
                    source: "ocr",
                    addedAt: now,
                    reviewState: .new,
                    nextReviewAt: now
                )
            )
        }
        return result
    }
}
