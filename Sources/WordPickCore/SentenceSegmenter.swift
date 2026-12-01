import CoreGraphics
import Foundation

/// 可被用户选中的句子：文本 + 原始 token 索引（按阅读顺序）。
/// 单栏阅读顺序输入下索引连续；实现仍用数组，避免对多栏版面做未验证的假设。
public struct Sentence: Equatable, Sendable {
    public let text: String
    public let tokenIndices: [Int]

    public init(text: String, tokenIndices: [Int]) {
        self.text = text
        self.tokenIndices = tokenIndices
    }
}

/// 确定性句子组装：几何聚行 → 行内按水平位置排序 → 依句末标点切句。
/// 纯函数、不依赖 Vision 运行时，也不使用任何平台语言模型。
public struct SentenceSegmenter: Sendable {
    /// 同一行的判定阈值：词框中线与行基线之差不超过行高的该比例。
    private static let lineToleranceRatio: CGFloat = 0.6
    private static let terminalPunctuation: Set<Character> = [".", "!", "?"]
    private static let trailingClosers: Set<Character> = ["\"", "”", "’", "'", ")", "）", "」", "』"]

    public init() {}

    public func sentences(from tokens: [WordToken]) -> [Sentence] {
        guard !tokens.isEmpty else { return [] }

        var result: [Sentence] = []
        var currentIndices: [Int] = []
        var currentWords: [String] = []

        func flush() {
            guard !currentWords.isEmpty else { return }
            result.append(
                Sentence(
                    text: currentWords.joined(separator: " "),
                    tokenIndices: currentIndices
                )
            )
            currentIndices = []
            currentWords = []
        }

        for index in readingOrder(of: tokens) {
            let word = tokens[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else { continue }
            currentIndices.append(index)
            currentWords.append(word)
            if Self.endsSentence(word) {
                flush()
            }
        }
        flush()
        return result
    }

    // MARK: - 阅读顺序

    /// 先按垂直中线聚行（与行基线比较），再在每行内按 `minX` 升序；同位置用原始下标兜底保证稳定。
    private func readingOrder(of tokens: [WordToken]) -> [Int] {
        let byVertical = tokens.indices.sorted { left, right in
            let lhs = tokens[left].boundingBox
            let rhs = tokens[right].boundingBox
            if lhs.midY != rhs.midY { return lhs.midY < rhs.midY }
            if lhs.minX != rhs.minX { return lhs.minX < rhs.minX }
            return left < right
        }

        var lines: [[Int]] = []
        var baselines: [CGFloat] = []
        var heights: [CGFloat] = []

        for index in byVertical {
            let box = tokens[index].boundingBox
            let height = max(box.height, 0.000_001)
            if let last = lines.indices.last {
                let tolerance = Self.lineToleranceRatio * max(heights[last], height)
                if abs(box.midY - baselines[last]) <= tolerance {
                    lines[last].append(index)
                    heights[last] = max(heights[last], height)
                    continue
                }
            }
            lines.append([index])
            baselines.append(box.midY)
            heights.append(height)
        }

        return lines.flatMap { line in
            line.sorted { left, right in
                let lhs = tokens[left].boundingBox.minX
                let rhs = tokens[right].boundingBox.minX
                if lhs != rhs { return lhs < rhs }
                return left < right
            }
        }
    }

    // MARK: - 句末判定

    /// 句末标点可后接引号或右括号；这类收尾字符不参与判定。
    private static func endsSentence(_ word: String) -> Bool {
        var characters = Array(word)
        while let last = characters.last, trailingClosers.contains(last) {
            characters.removeLast()
        }
        guard let last = characters.last else { return false }
        return terminalPunctuation.contains(last)
    }
}
