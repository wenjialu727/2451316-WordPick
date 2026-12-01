import XCTest
@testable import WordPickCore

final class WordBookIntakeTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func marked(
        _ text: String,
        lemma: String,
        band: WordBand = .cet4,
        isNewWord: Bool
    ) -> MarkedWordToken {
        MarkedWordToken(
            token: WordToken(text: text, boundingBox: .zero),
            lemma: lemma,
            band: band,
            isNewWord: isNewWord
        )
    }

    /// 词条字段来源：ecdict.mini.csv 第 26 行同类写法（音标 + 中文释义）。
    private func dictionary() -> DictionaryService {
        DictionaryService(entries: [
            OfflineDictionaryEntry(
                lemma: "abandon",
                phonetic: "ə'bændən",
                partOfSpeech: "vt.",
                chineseMeanings: ["v. 放弃, 抛弃"],
                englishMeanings: []
            )
        ])
    }

    func testOnlyNewWordsAreIncluded() {
        let intake = WordBookIntake(dictionary: dictionary())
        let tokens = [
            marked("abandon", lemma: "abandon", isNewWord: true),
            marked("the", lemma: "the", band: .basic, isNewWord: false),
        ]

        let entries = intake.entries(
            from: tokens,
            sentenceTokenIndices: [0, 1],
            existingLemmas: [],
            now: now
        )

        XCTAssertEqual(entries.count, 1)
        let entry = entries[0]
        XCTAssertEqual(entry.lemma, "abandon")
        XCTAssertEqual(entry.surfaceForm, "abandon")
        XCTAssertEqual(entry.band, .cet4)
        XCTAssertEqual(entry.phonetic, "ə'bændən")
        XCTAssertEqual(entry.meanings, ["v. 放弃, 抛弃"])
        XCTAssertEqual(entry.source, "ocr")
        XCTAssertEqual(entry.reviewState, .new)
        XCTAssertEqual(entry.addedAt, now)
        XCTAssertEqual(entry.nextReviewAt, now)
    }

    func testDuplicateLemmaIsAddedOnce() {
        let intake = WordBookIntake(dictionary: dictionary())
        let tokens = [
            marked("abandon", lemma: "abandon", isNewWord: true),
            marked("abandoned", lemma: "abandon", isNewWord: true),
        ]

        let entries = intake.entries(
            from: tokens,
            sentenceTokenIndices: [0, 1],
            existingLemmas: [],
            now: now
        )

        XCTAssertEqual(entries.map(\.lemma), ["abandon"])
        XCTAssertEqual(entries[0].surfaceForm, "abandon")
    }

    func testExistingLemmaIsSkipped() {
        let intake = WordBookIntake(dictionary: dictionary())
        let tokens = [marked("abandon", lemma: "abandon", isNewWord: true)]

        let entries = intake.entries(
            from: tokens,
            sentenceTokenIndices: [0],
            existingLemmas: ["abandon"],
            now: now
        )

        XCTAssertTrue(entries.isEmpty)
    }

    func testMissingDictionaryFieldsStayEmptyAndBadIndicesAreIgnored() {
        let intake = WordBookIntake(dictionary: nil)
        let tokens = [marked("zzz", lemma: "zzz", band: .unknown, isNewWord: true)]

        let entries = intake.entries(
            from: tokens,
            sentenceTokenIndices: [0, 99],
            existingLemmas: [],
            now: now
        )

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].phonetic, "")
        XCTAssertTrue(entries[0].meanings.isEmpty)
        XCTAssertEqual(entries[0].band, .unknown)
    }
}
