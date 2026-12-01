import XCTest
@testable import WordPickCore

final class ReviewQueueBuilderTests: XCTestCase {
    private let builder = ReviewQueueBuilder()
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func entry(
        lemma: String,
        nextReviewAt: Date,
        addedAt: Date? = nil
    ) -> WordEntry {
        WordEntry(
            lemma: lemma,
            surfaceForm: lemma,
            addedAt: addedAt ?? nextReviewAt,
            reviewState: .learning,
            nextReviewAt: nextReviewAt
        )
    }

    func testEmptyListProducesEmptyQueue() {
        XCTAssertTrue(builder.dueEntries([], now: base).isEmpty)
    }

    func testFutureEntriesAreExcluded() {
        let entries = [
            entry(lemma: "due", nextReviewAt: base.addingTimeInterval(-10)),
            entry(lemma: "later", nextReviewAt: base.addingTimeInterval(3_600)),
        ]

        XCTAssertEqual(builder.dueEntries(entries, now: base).map(\.lemma), ["due"])
    }

    func testEarlierDueComesFirst() {
        let entries = [
            entry(lemma: "late", nextReviewAt: base.addingTimeInterval(-60)),
            entry(lemma: "early", nextReviewAt: base.addingTimeInterval(-600)),
            entry(lemma: "middle", nextReviewAt: base.addingTimeInterval(-300)),
        ]

        XCTAssertEqual(
            builder.dueEntries(entries, now: base).map(\.lemma),
            ["early", "middle", "late"]
        )
    }

    func testIdenticalTimestampsFallBackToAddedAtThenLemma() {
        let sameReview = base.addingTimeInterval(-60)
        let entries = [
            entry(lemma: "zeta", nextReviewAt: sameReview, addedAt: sameReview),
            entry(lemma: "beta", nextReviewAt: sameReview, addedAt: sameReview),
            entry(lemma: "alpha", nextReviewAt: sameReview, addedAt: sameReview.addingTimeInterval(-120)),
        ]

        XCTAssertEqual(
            builder.dueEntries(entries, now: base).map(\.lemma),
            ["alpha", "beta", "zeta"]
        )
    }
}
