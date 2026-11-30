import XCTest
@testable import WordPickCore

/// 模型契约：字段存取、枚举取值集合、Codable 往返。
final class WordModelTests: XCTestCase {

    private func makeEntry(
        id: UUID = UUID(),
        lemma: String = "exacerbate",
        state: ReviewState = .new
    ) -> WordEntry {
        WordEntry(
            id: id,
            lemma: lemma,
            surfaceForm: "exacerbated",
            band: .ielts,
            phonetic: "/ɪɡˈzæsəbeɪt/",
            meanings: ["使恶化；使加剧"],
            source: "passage-1",
            addedAt: Date(timeIntervalSince1970: 1_700_000_000),
            reviewState: state,
            nextReviewAt: Date(timeIntervalSince1970: 1_700_086_400)
        )
    }

    func testWordEntryPreservesAllFields() {
        let entry = makeEntry()
        XCTAssertEqual(entry.lemma, "exacerbate")
        XCTAssertEqual(entry.surfaceForm, "exacerbated")
        XCTAssertEqual(entry.band, .ielts)
        XCTAssertEqual(entry.phonetic, "/ɪɡˈzæsəbeɪt/")
        XCTAssertEqual(entry.meanings, ["使恶化；使加剧"])
        XCTAssertEqual(entry.source, "passage-1")
        XCTAssertEqual(entry.addedAt, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(entry.reviewState, .new)
        XCTAssertEqual(entry.nextReviewAt, Date(timeIntervalSince1970: 1_700_086_400))
    }

    func testWordEntryDefaultsNextReviewToAddedAt() {
        let addedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let entry = WordEntry(lemma: "mitigate", surfaceForm: "mitigate", addedAt: addedAt)
        XCTAssertEqual(entry.nextReviewAt, addedAt)
        XCTAssertEqual(entry.band, .unknown)
        XCTAssertEqual(entry.reviewState, .new)
        XCTAssertTrue(entry.meanings.isEmpty)
    }

    func testPassagePreservesAllFields() {
        let passage = Passage(
            title: "Why Reading Matters",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            imageName: "page-001.jpg",
            fullText: "Reading widely expands your vocabulary."
        )
        XCTAssertEqual(passage.title, "Why Reading Matters")
        XCTAssertEqual(passage.createdAt, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(passage.imageName, "page-001.jpg")
        XCTAssertEqual(passage.fullText, "Reading widely expands your vocabulary.")
    }

    func testReviewStateCases() {
        XCTAssertEqual(Set(ReviewState.allCases), [.new, .learning, .mastered])
        XCTAssertEqual(ReviewState.allCases.count, 3)
    }

    func testWordBandCases() {
        XCTAssertEqual(
            Set(WordBand.allCases),
            [.basic, .cet4, .cet6, .ielts, .c2, .unknown]
        )
        XCTAssertEqual(WordBand.allCases.count, 6)
    }

    func testWordEntryCodableRoundTrip() throws {
        let entry = makeEntry()
        let data = try JSONEncoder().encode(entry)
        let decoded = try JSONDecoder().decode(WordEntry.self, from: data)
        XCTAssertEqual(decoded, entry)
    }

    func testPassageCodableRoundTrip() throws {
        let passage = Passage(
            title: "Grammar in Use",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            imageName: "page-002.jpg",
            fullText: "Practice makes perfect."
        )
        let data = try JSONEncoder().encode(passage)
        let decoded = try JSONDecoder().decode(Passage.self, from: data)
        XCTAssertEqual(decoded, passage)
    }

    func testWordBookCodableRoundTrip() throws {
        let book = WordBook(entries: [
            makeEntry(lemma: "exacerbate", state: .new),
            makeEntry(lemma: "mitigate", state: .learning),
            makeEntry(lemma: "ubiquitous", state: .mastered)
        ])
        let data = try JSONEncoder().encode(book)
        let decoded = try JSONDecoder().decode(WordBook.self, from: data)
        XCTAssertEqual(decoded, book)
    }

    func testWordBookStatistics() {
        let book = WordBook(entries: [
            makeEntry(lemma: "a", state: .new),
            makeEntry(lemma: "b", state: .new),
            makeEntry(lemma: "c", state: .learning),
            makeEntry(lemma: "d", state: .mastered)
        ])
        XCTAssertEqual(book.totalCount, 4)
        XCTAssertEqual(book.count(for: .new), 2)
        XCTAssertEqual(book.count(for: .learning), 1)
        XCTAssertEqual(book.count(for: .mastered), 1)

        let counts = book.countsByState
        XCTAssertEqual(counts[.new], 2)
        XCTAssertEqual(counts[.learning], 1)
        XCTAssertEqual(counts[.mastered], 1)
    }

    func testEmptyWordBookStatistics() {
        let book = WordBook()
        XCTAssertEqual(book.totalCount, 0)
        XCTAssertEqual(book.count(for: .new), 0)
        XCTAssertEqual(book.countsByState, [.new: 0, .learning: 0, .mastered: 0])
    }
}
