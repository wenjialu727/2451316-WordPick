import XCTest
@testable import WordPickCore

final class ReviewSessionTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func entries(_ lemmas: [String]) -> [WordEntry] {
        lemmas.map {
            WordEntry(lemma: $0, surfaceForm: $0, addedAt: base, reviewState: .learning, nextReviewAt: base)
        }
    }

    func testInitialPhaseIsFrontWithFirstEntry() {
        let session = ReviewSession(entries: entries(["alpha", "beta"]))
        XCTAssertEqual(session.phase, .front)
        XCTAssertEqual(session.current?.lemma, "alpha")
        XCTAssertEqual(session.summary.total, 2)
    }

    func testRevealMovesToBack() {
        var session = ReviewSession(entries: entries(["alpha"]))
        session.reveal()
        XCTAssertEqual(session.phase, .back)
        session.reveal()
        XCTAssertEqual(session.phase, .back)
    }

    func testRatingBeforeRevealIsIgnored() {
        var session = ReviewSession(entries: entries(["alpha"]))
        let advance = session.rate(.known, now: base)
        XCTAssertNil(advance)
        XCTAssertEqual(session.phase, .front)
        XCTAssertEqual(session.current?.lemma, "alpha")
        XCTAssertEqual(session.summary.known, 0)
    }

    func testRatingsAreCountedByCategory() {
        var session = ReviewSession(entries: entries(["alpha", "beta", "gamma", "delta"]))
        for rating in [ReviewRating.known, .fuzzy, .unknown, .known] {
            session.reveal()
            session.rate(rating, now: base)
        }
        XCTAssertEqual(session.summary, ReviewSession.Summary(total: 4, known: 2, fuzzy: 1, unknown: 1))
    }

    func testSessionFinishesAfterLastCard() {
        var session = ReviewSession(entries: entries(["alpha", "beta"]))
        session.reveal()
        session.rate(.known, now: base)
        XCTAssertEqual(session.phase, .front)
        XCTAssertEqual(session.current?.lemma, "beta")

        session.reveal()
        session.rate(.unknown, now: base)
        XCTAssertEqual(session.phase, .finished)
        XCTAssertNil(session.current)
        XCTAssertNil(session.rate(.known, now: base))
    }

    func testSummaryCountsSumToTotal() {
        var session = ReviewSession(entries: entries(["alpha", "beta", "gamma"]))
        for rating in [ReviewRating.fuzzy, .fuzzy, .unknown] {
            session.reveal()
            session.rate(rating, now: base)
        }
        let summary = session.summary
        XCTAssertEqual(summary.known + summary.fuzzy + summary.unknown, summary.total)
        XCTAssertEqual(summary.total, 3)
    }

    func testKnownRatingAdvancesScheduleAndState() {
        // 真实链路：WordBookIntake 产出 .new（步数 0），首次「认识」后进入 1 天间隔。
        var session = ReviewSession(entries: [
            WordEntry(lemma: "alpha", surfaceForm: "alpha", addedAt: base, reviewState: .new, nextReviewAt: base)
        ])
        session.reveal()

        let advance = session.rate(.known, now: base)

        XCTAssertEqual(advance?.outcome.intervalDays, 1)
        XCTAssertEqual(advance?.outcome.completedStep, 1)
        XCTAssertEqual(advance?.entry.reviewState, .learning)
        XCTAssertEqual(advance?.entry.nextReviewAt, advance?.outcome.nextReviewAt)
        XCTAssertGreaterThan(advance?.entry.nextReviewAt ?? base, base)
    }

    func testUnknownRatingResetsIntervalToFirstStep() {
        var session = ReviewSession(entries: entries(["alpha"]))
        session.reveal()

        let advance = session.rate(.unknown, now: base)

        XCTAssertEqual(advance?.outcome.intervalDays, FixedIntervalReviewScheduler.defaultIntervalsInDays[0])
        XCTAssertEqual(advance?.outcome.completedStep, 0)
        XCTAssertEqual(advance?.entry.reviewState, .learning)
    }
}
