import Foundation

/// 用户收集的生词集合，并提供总数与按掌握度分组的统计。
public struct WordBook: Codable, Equatable, Sendable {
    public var entries: [WordEntry]

    public init(entries: [WordEntry] = []) {
        self.entries = entries
    }

    /// 生词总数。
    public var totalCount: Int {
        entries.count
    }

    /// 指定掌握度下的生词数量。
    public func count(for state: ReviewState) -> Int {
        entries.reduce(0) { partial, entry in
            entry.reviewState == state ? partial + 1 : partial
        }
    }

    /// 按掌握度分组的计数，包含全部三个状态（无对应词条时为 0）。
    public var countsByState: [ReviewState: Int] {
        var counts: [ReviewState: Int] = [:]
        for state in ReviewState.allCases {
            counts[state] = count(for: state)
        }
        return counts
    }
}
