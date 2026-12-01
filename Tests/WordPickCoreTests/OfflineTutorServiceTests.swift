import XCTest
@testable import WordPickCore

final class OfflineTutorServiceTests: XCTestCase {
    private struct FixtureEntry: Decodable {
        let lemma: String?
        let phonetic: String?
        let partOfSpeech: String?
        let chineseMeanings: [String]?
        let englishMeanings: [String]?
    }

    /// 复用 C3 已审查的 fixture：逐字段对应 ecdict.mini.csv 第 26 / 27 / 28 行。
    private func makeEntries() throws -> [OfflineDictionaryEntry] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "dictionary-fixture", withExtension: "json"))
        let stored = try JSONDecoder().decode([String: FixtureEntry].self, from: Data(contentsOf: url))
        return stored.map { key, value in
            OfflineDictionaryEntry(
                lemma: value.lemma ?? key,
                phonetic: value.phonetic ?? "",
                partOfSpeech: value.partOfSpeech ?? "",
                chineseMeanings: value.chineseMeanings ?? [],
                englishMeanings: value.englishMeanings ?? []
            )
        }
    }

    private func makeService() throws -> OfflineTutorService {
        let entries = try makeEntries()
        let vocabulary = VocabularyIndex(basic: [], knownWords: Set(entries.map(\.lemma)))
        return OfflineTutorService(
            lemmatizer: RuleLemmatizer(vocabulary: vocabulary),
            dictionary: DictionaryService(entries: entries)
        )
    }

    private func request(_ sentence: String) -> TutorRequest {
        TutorRequest(sentence: sentence, conversationId: UUID())
    }

    // 来源：ecdict.mini.csv 第 26 行（inconsequence）。
    func testDictionaryBackedWordBecomesTroubleWord() async throws {
        let explanation = try await makeService().explain(request("Inconsequence matters."))
        XCTAssertEqual(
            explanation.difficultWords,
            [
                DifficultWord(
                    word: "inconsequence",
                    meaning: "n. 不合理, 矛盾, 不切题",
                    phonetic: "in'kɒnsikwәns",
                    partOfSpeech: "",
                    band: nil
                )
            ]
        )
    }

    func testUnlistedWordIsSkipped() async throws {
        let explanation = try await makeService().explain(request("Inconsequence notbundled."))
        XCTAssertEqual(explanation.difficultWords.map(\.word), ["inconsequence"])
    }

    // 来源：ecdict.mini.csv 第 28 行（nite）；partOfSpeech 缺失保持空串，英文释义为空不影响中文释义取用。
    func testMissingFieldsStayEmpty() async throws {
        let explanation = try await makeService().explain(request("Nite falls."))
        XCTAssertEqual(
            explanation.difficultWords,
            [
                DifficultWord(
                    word: "nite",
                    meaning: "n. 夜间（等于night）",
                    phonetic: "nait",
                    partOfSpeech: "",
                    band: nil
                )
            ]
        )
    }

    func testNoDictionaryHitReturnsValidEmptyResult() async throws {
        let explanation = try await makeService().explain(request("zzz qqq."))
        XCTAssertTrue(explanation.difficultWords.isEmpty)
        XCTAssertTrue(explanation.grammarPoints.isEmpty)
        XCTAssertEqual(explanation.source, .offlineFallback)
    }

    func testSourceIsMarkedAsOfflineWithFixedNotice() async throws {
        let explanation = try await makeService().explain(request("Inconsequence matters."))
        XCTAssertEqual(explanation.source, .offlineFallback)
        XCTAssertTrue(explanation.grammarPoints.isEmpty)
        XCTAssertEqual(explanation.semanticReading, OfflineTutorService.semanticReadingNotice)
        XCTAssertFalse(explanation.semanticReading.isEmpty)
    }

    func testRepeatedLemmaIsReportedOnce() async throws {
        let explanation = try await makeService().explain(request("Nite nite."))
        XCTAssertEqual(explanation.difficultWords.map(\.word), ["nite"])
    }

    func testConversationIdentifierIsEchoed() async throws {
        let request = TutorRequest(sentence: "Nite.", conversationId: UUID())
        let explanation = try await makeService().explain(request)
        XCTAssertEqual(explanation.conversationId, request.conversationId)
    }
}
