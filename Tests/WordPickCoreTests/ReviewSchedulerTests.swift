import XCTest
@testable import WordPickCore

/// 固定间隔调度：1/3/7/14/30 天推进、到顶保持 30 天、失败重置 1 天。
final class ReviewSchedulerTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private var startDate: Date {
        Date(timeIntervalSince1970: 1_700_000_000)
    }

    func testDefaultIntervals() {
        let scheduler = FixedIntervalReviewScheduler()
        XCTAssertEqual(scheduler.intervalsInDays, [1, 3, 7, 14, 30])
    }

    func testSuccessAdvancesThroughLadder() {
        let scheduler = FixedIntervalReviewScheduler(calendar: calendar)
        var step = 0
        var date = startDate
        var observed: [Int] = []

        for _ in 0..<6 {
            let outcome = scheduler.nextReview(after: date, completedStep: step, succeeded: true)
            observed.append(outcome.intervalDays)
            step = outcome.completedStep
            date = outcome.nextReviewAt
        }

        XCTAssertEqual(observed, [1, 3, 7, 14, 30, 30])
    }

    func testNextReviewDateIsIntervalDaysAfterReviewDate() {
        let scheduler = FixedIntervalReviewScheduler(calendar: calendar)
        let outcome = scheduler.nextReview(after: startDate, completedStep: 2, succeeded: true)

        XCTAssertEqual(outcome.intervalDays, 7)
        XCTAssertEqual(outcome.completedStep, 3)
        XCTAssertEqual(
            outcome.nextReviewAt,
            calendar.date(byAdding: .day, value: 7, to: startDate)
        )
    }

    func testFailureFromAnyStepResetsToOneDay() {
        let scheduler = FixedIntervalReviewScheduler(calendar: calendar)

        for step in 0...4 {
            let outcome = scheduler.nextReview(after: startDate, completedStep: step, succeeded: false)
            XCTAssertEqual(outcome.intervalDays, 1, "step \(step) should reset to 1 day")
            XCTAssertEqual(outcome.completedStep, 0)
            XCTAssertEqual(
                outcome.nextReviewAt,
                calendar.date(byAdding: .day, value: 1, to: startDate)
            )
        }
    }

    func testStepBeyondLadderStaysAtLastInterval() {
        let scheduler = FixedIntervalReviewScheduler(calendar: calendar)
        let outcome = scheduler.nextReview(after: startDate, completedStep: 99, succeeded: true)

        XCTAssertEqual(outcome.intervalDays, 30)
        XCTAssertEqual(outcome.completedStep, 5)
    }
}
