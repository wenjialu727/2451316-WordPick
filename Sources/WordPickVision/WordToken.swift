import CoreGraphics

/// 词级识别结果：文本 + 相对矫正图、y 轴向下的归一化框。
public struct WordToken: Equatable, Sendable {
    public let text: String
    public let boundingBox: CGRect

    public init(text: String, boundingBox: CGRect) {
        self.text = text
        self.boundingBox = boundingBox
    }
}
