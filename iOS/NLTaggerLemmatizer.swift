import Foundation
import NaturalLanguage

/// NaturalLanguage `.lemma` tag scheme 的同步适配器；返回结果须经词表验证才接受，
/// 空结果或未验证结果返回空串，让组合根回退规则实现。
struct NLTaggerLemmatizer: Lemmatizer {
    private let vocabulary: VocabularyIndex

    init(vocabulary: VocabularyIndex) {
        self.vocabulary = vocabulary
    }

    func lemma(for surfaceForm: String) -> String {
        let normalized = VocabularyText.normalize(surfaceForm)
        guard !normalized.isEmpty else { return "" }

        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = surfaceForm
        let fullRange = surfaceForm.startIndex..<surfaceForm.endIndex
        tagger.setLanguage(.english, range: fullRange)

        var token = fullRange.lowerBound
        while token < fullRange.upperBound {
            let result = tagger.tag(at: token, unit: .word, scheme: .lemma)
            guard let tag = result.0 else { break }
            let tokenRange = result.1
            let raw = tag.rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !raw.isEmpty {
                let candidate = VocabularyText.normalize(raw)
                if !candidate.isEmpty, vocabulary.contains(candidate) {
                    return candidate
                }
            }
            if tokenRange.upperBound >= fullRange.upperBound { break }
            token = tokenRange.upperBound
        }
        return ""
    }
}
