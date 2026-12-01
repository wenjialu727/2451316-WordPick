import CoreGraphics
import Foundation
import Vision
#if canImport(WordPickCore)
import WordPickCore
#endif

/// 词级 OCR：精确识别、英语为主，逐词切框后输出相对矫正图、y 轴向下的归一化框。
public enum WordOCR {

    /// 识别矫正图中的英文词元。每个词元的框来自 `VNRecognizedText.boundingBox(for:)`；
    /// 单次取框失败时退化为整行框按词数等分，避免整行丢失。
    public static func recognizeWords(in image: CGImage) throws -> [WordToken] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        guard let observations = request.results else { return [] }

        var tokens: [WordToken] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let lineText = candidate.string
            let ranges = wordRanges(in: lineText)
            guard !ranges.isEmpty else { continue }
            let lineBox = observation.boundingBox

            for (index, range) in ranges.enumerated() {
                let cleaned = lineText[range].trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { continue }

                let visionBox = (try? candidate.boundingBox(for: range))?.boundingBox
                    ?? fallbackBox(lineBox: lineBox, wordIndex: index, wordCount: ranges.count)
                tokens.append(
                    WordToken(
                        text: cleaned,
                        boundingBox: CoordinateConversion.visionToTopLeftNormalized(visionBox)
                    )
                )
            }
        }
        return tokens
    }

    /// 按空白切出每个词的字符区间（跨行断词保持原样，不做合并）。
    static func wordRanges(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        var index = text.startIndex

        while index < text.endIndex {
            let character = text[index]
            if character.isWhitespace {
                if let wordStart = start {
                    ranges.append(wordStart..<index)
                    start = nil
                }
            } else if start == nil {
                start = index
            }
            index = text.index(after: index)
        }
        if let wordStart = start {
            ranges.append(wordStart..<text.endIndex)
        }
        return ranges
    }

    /// 取框失败时的降级：整行框按词数等分。
    static func fallbackBox(lineBox: CGRect, wordIndex: Int, wordCount: Int) -> CGRect {
        guard wordCount > 0 else { return lineBox }
        let width = lineBox.width / CGFloat(wordCount)
        return CGRect(
            x: lineBox.minX + width * CGFloat(wordIndex),
            y: lineBox.minY,
            width: width,
            height: lineBox.height
        )
    }
}
