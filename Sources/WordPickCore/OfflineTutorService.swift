import Foundation

/// 离线兜底讲解：只用 C3 已审查的离线词典数据拼装难词，不生成语法分析、不补写释义。
public struct OfflineTutorService: TutorService {
    /// 离线语义解读固定文案；这是 UI 说明，不是语言数据。
    public static let semanticReadingNotice = "离线模式：以下为句中可查证词条，未提供 AI 语义解读。"

    private let lemmatizer: any Lemmatizer
    private let dictionary: DictionaryService

    public init(lemmatizer: any Lemmatizer, dictionary: DictionaryService) {
        self.lemmatizer = lemmatizer
        self.dictionary = dictionary
    }

    public func explain(_ request: TutorRequest) async throws -> Explanation {
        var seen = Set<String>()
        var difficultWords: [DifficultWord] = []

        for surfaceForm in Self.words(in: request.sentence) {
            let lemma = lemmatizer.lemma(for: surfaceForm)
            guard !lemma.isEmpty, seen.insert(lemma).inserted else { continue }
            // 未收录或没有中文释义的词一律跳过，不用占位文本填充。
            guard let entry = dictionary.lookup(lemma), let meaning = entry.chineseMeanings.first else { continue }
            difficultWords.append(
                DifficultWord(
                    word: lemma,
                    meaning: meaning,
                    phonetic: entry.phonetic,
                    partOfSpeech: entry.partOfSpeech,
                    band: nil
                )
            )
        }

        return Explanation(
            conversationId: request.conversationId,
            grammarPoints: [],
            semanticReading: Self.semanticReadingNotice,
            difficultWords: difficultWords,
            source: .offlineFallback
        )
    }

    /// 按空白切词，再用与标注一致的归一化去除首尾句读；词内撇号与连字符保留。
    static func words(in sentence: String) -> [String] {
        sentence
            .split(whereSeparator: \.isWhitespace)
            .map { VocabularyText.normalize(String($0)) }
            .filter { !$0.isEmpty }
    }
}
