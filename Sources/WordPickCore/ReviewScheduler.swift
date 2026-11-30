import Foundation

/// 一次复习调度产出的结果。
public struct ReviewOutcome: Equatable, Sendable {
    /// 本次采用的间隔天数。
    public let intervalDays: Int
    /// 下一次复习时间。
    public let nextReviewAt: Date
    /// 进入下一轮时应传入的已完成步数。
    public let completedStep: Int

    public init(intervalDays: Int, nextReviewAt: Date, completedStep: Int) {
        self.intervalDays = intervalDays
        self.nextReviewAt = nextReviewAt
        self.completedStep = completedStep
    }
}

/// 复习调度契约：根据复习结果计算下一次复习时间。
public protocol ReviewScheduler: Sendable {
    /// 升序的间隔天数阶梯。
    var intervalsInDays: [Int] { get }
    /// 计算下一次复习；`completedStep` 为已成功的复习次数（0 起步）。
    func nextReview(after date: Date, completedStep: Int, succeeded: Bool) -> ReviewOutcome
}

/// 固定间隔调度：成功时沿 1/3/7/14/30 天阶梯推进，到顶后停在 30 天；失败重置为 1 天。
public struct FixedIntervalReviewScheduler: ReviewScheduler {
    public static let defaultIntervalsInDays = [1, 3, 7, 14, 30]

    public let intervalsInDays: [Int]
    private let calendar: Calendar

    public init(
        intervalsInDays: [Int] = FixedIntervalReviewScheduler.defaultIntervalsInDays,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.intervalsInDays = intervalsInDays.isEmpty
            ? FixedIntervalReviewScheduler.defaultIntervalsInDays
            : intervalsInDays
        self.calendar = calendar
    }

    public func nextReview(after date: Date, completedStep: Int, succeeded: Bool) -> ReviewOutcome {
        let lastStep = intervalsInDays.count - 1
        let clampedStep = min(max(completedStep, 0), lastStep)

        let intervalDays: Int
        let nextStep: Int
        if succeeded {
            intervalDays = intervalsInDays[clampedStep]
            nextStep = min(completedStep + 1, intervalsInDays.count)
        } else {
            intervalDays = intervalsInDays[0]
            nextStep = 0
        }

        let nextDate = calendar.date(byAdding: .day, value: intervalDays, to: date)
            ?? date.addingTimeInterval(TimeInterval(intervalDays) * 86_400)
        return ReviewOutcome(intervalDays: intervalDays, nextReviewAt: nextDate, completedStep: nextStep)
    }
}
