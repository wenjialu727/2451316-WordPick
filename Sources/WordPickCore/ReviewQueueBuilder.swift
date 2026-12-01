import Foundation

/// 复习队列生成：只取到期条目，顺序确定。
public struct ReviewQueueBuilder: Sendable {
    public init() {}

    /// 排序键依次为：下次复习时间 → 加入时间 → lemma → id 兜底。
    public func dueEntries(_ entries: [WordEntry], now: Date = Date()) -> [WordEntry] {
        entries
            .filter { $0.nextReviewAt <= now }
            .sorted { left, right in
                if left.nextReviewAt != right.nextReviewAt { return left.nextReviewAt < right.nextReviewAt }
                if left.addedAt != right.addedAt { return left.addedAt < right.addedAt }
                if left.lemma != right.lemma { return left.lemma < right.lemma }
                return left.id.uuidString < right.id.uuidString
            }
    }
}
