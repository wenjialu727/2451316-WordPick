import Foundation

/// 一篇被拍摄或导入的英语文章页。
public struct Passage: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var createdAt: Date
    public var imageName: String
    public var fullText: String

    public init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = Date(),
        imageName: String = "",
        fullText: String = ""
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.imageName = imageName
        self.fullText = fullText
    }
}
