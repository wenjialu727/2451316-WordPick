import Foundation

/// 生词从"新学"到"掌握"的进度状态，由复习表现驱动。
public enum ReviewState: String, Codable, CaseIterable, Equatable, Sendable {
    case new
    case learning
    case mastered
}

/// 词频分级：按词表把词分层，用于判定"这词对你是不是生词"。
public enum WordBand: String, Codable, CaseIterable, Equatable, Sendable {
    case basic
    case cet4
    case cet6
    case ielts
    case c2
    case unknown
}

/// 生词本中的一个词条。`lemma` 是词典原形，`surfaceForm` 是原文中的变形。
/// `meanings` 只存放来自可信词典的释义，未知时留空，不编造。
public struct WordEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var lemma: String
    public var surfaceForm: String
    public var band: WordBand
    public var phonetic: String
    public var meanings: [String]
    public var source: String
    public var addedAt: Date
    public var reviewState: ReviewState
    public var nextReviewAt: Date

    public init(
        id: UUID = UUID(),
        lemma: String,
        surfaceForm: String,
        band: WordBand = .unknown,
        phonetic: String = "",
        meanings: [String] = [],
        source: String = "",
        addedAt: Date = Date(),
        reviewState: ReviewState = .new,
        nextReviewAt: Date? = nil
    ) {
        self.id = id
        self.lemma = lemma
        self.surfaceForm = surfaceForm
        self.band = band
        self.phonetic = phonetic
        self.meanings = meanings
        self.source = source
        self.addedAt = addedAt
        self.reviewState = reviewState
        self.nextReviewAt = nextReviewAt ?? addedAt
    }
}
