import CoreGraphics

public struct MarkedWordToken: Equatable, Sendable {
    public let token: WordToken
    public let lemma: String
    public let band: WordBand
    public let isNewWord: Bool

    public var text: String { token.text }
    public var boundingBox: CGRect { token.boundingBox }

    public init(token: WordToken, lemma: String, band: WordBand, isNewWord: Bool) {
        self.token = token
        self.lemma = lemma
        self.band = band
        self.isNewWord = isNewWord
    }
}

public struct VocabMarkingResult: Equatable, Sendable {
    public let markedTokens: [MarkedWordToken]
    public let newWordCount: Int

    public init(markedTokens: [MarkedWordToken]) {
        self.markedTokens = markedTokens
        self.newWordCount = markedTokens.reduce(0) { $0 + ($1.isNewWord ? 1 : 0) }
    }
}

/// 只消费 OCR token 与同步 Lemmatizer，不依赖 Vision、View 或 ViewModel。
/// 无状态且两个字段均 Sendable，因此可作为常量跨并发域共享。
public struct VocabMarkingService: Sendable {
    public let vocabulary: VocabularyIndex
    public let lemmatizer: any Lemmatizer

    public init(vocabulary: VocabularyIndex, lemmatizer: any Lemmatizer) {
        self.vocabulary = vocabulary
        self.lemmatizer = lemmatizer
    }

    public func mark(_ tokens: [WordToken]) -> VocabMarkingResult {
        let marked = tokens.map { token in
            let lemma = lemmatizer.lemma(for: token.text)
            let band = vocabulary.band(for: lemma)
            return MarkedWordToken(
                token: token,
                lemma: lemma,
                band: band,
                isNewWord: band != .basic
            )
        }
        return VocabMarkingResult(markedTokens: marked)
    }
}
