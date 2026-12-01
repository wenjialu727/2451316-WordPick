import Foundation

/// 一次自评的三档结果。
public enum ReviewRating: String, CaseIterable, Equatable, Sendable {
    case known
    case fuzzy
    case unknown
}

/// 评分推进后交给上层的产物：更新后的条目 + 调度结果。会话自身不写仓库。
public struct ReviewAdvance: Equatable, Sendable {
    public let entry: WordEntry
    public let outcome: ReviewOutcome

    public init(entry: WordEntry, outcome: ReviewOutcome) {
        self.entry = entry
        self.outcome = outcome
    }
}

/// 值类型复习会话状态机：正面 → 翻面 → 自评 → 下一条 / 结束。
/// 非法迁移（未翻面就评分、翻面后再翻面）一律忽略。
public struct ReviewSession: Sendable {
    public enum Phase: String, Equatable, Sendable {
        case front
        case back
        case finished
    }

    public struct Summary: Equatable, Sendable {
        public let total: Int
        public let known: Int
        public let fuzzy: Int
        public let unknown: Int

        public init(total: Int, known: Int, fuzzy: Int, unknown: Int) {
            self.total = total
            self.known = known
            self.fuzzy = fuzzy
            self.unknown = unknown
        }
    }

    private let entries: [WordEntry]
    private let scheduler: any ReviewScheduler
    private var steps: [UUID: Int]
    private var index = 0
    private var isRevealed = false
    private var knownCount = 0
    private var fuzzyCount = 0
    private var unknownCount = 0

    public init(entries: [WordEntry], scheduler: any ReviewScheduler = FixedIntervalReviewScheduler()) {
        self.entries = entries
        self.scheduler = scheduler
        self.steps = entries.reduce(into: [UUID: Int]()) { partial, entry in
            partial[entry.id] = Self.initialStep(for: entry.reviewState, intervals: scheduler.intervalsInDays)
        }
    }

    public var phase: Phase {
        guard entries.indices.contains(index) else { return .finished }
        return isRevealed ? .back : .front
    }

    public var current: WordEntry? {
        entries.indices.contains(index) ? entries[index] : nil
    }

    public var summary: Summary {
        Summary(total: entries.count, known: knownCount, fuzzy: fuzzyCount, unknown: unknownCount)
    }

    /// 只在正面生效；反面或已结束时忽略。
    public mutating func reveal() {
        guard phase == .front else { return }
        isRevealed = true
    }

    /// 只在反面生效；返回 nil 表示本次评分被忽略。
    @discardableResult
    public mutating func rate(_ rating: ReviewRating, now: Date = Date()) -> ReviewAdvance? {
        guard phase == .back, let entry = current else { return nil }

        let succeeded = rating == .known
        let step = steps[entry.id] ?? 0
        let outcome = scheduler.nextReview(after: now, completedStep: step, succeeded: succeeded)
        steps[entry.id] = succeeded ? outcome.completedStep : 0

        switch rating {
        case .known: knownCount += 1
        case .fuzzy: fuzzyCount += 1
        case .unknown: unknownCount += 1
        }

        var updated = entry
        updated.nextReviewAt = outcome.nextReviewAt
        updated.reviewState = Self.state(
            after: outcome,
            succeeded: succeeded,
            intervals: scheduler.intervalsInDays
        )

        index += 1
        isRevealed = false
        return ReviewAdvance(entry: updated, outcome: outcome)
    }

    private static func initialStep(for state: ReviewState, intervals: [Int]) -> Int {
        switch state {
        case .new: return 0
        case .learning: return 1
        case .mastered: return intervals.count
        }
    }

    private static func state(after outcome: ReviewOutcome, succeeded: Bool, intervals: [Int]) -> ReviewState {
        if succeeded, outcome.completedStep >= intervals.count { return .mastered }
        return .learning
    }
}
