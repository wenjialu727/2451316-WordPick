import CoreGraphics
import Foundation
import WordPickCore
import WordPickVision

/// 词级命中率与行级 CER 的计算。全部为纯函数，便于推理与复用。
enum Metrics {

    /// 词级命中阈值：IoU ≥ 0.5 且文本等价。
    static let iouThreshold: CGFloat = 0.5

    static func iou(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let intersection = a.intersection(b)
        guard !intersection.isNull else { return 0 }
        let intersectionArea = intersection.width * intersection.height
        guard intersectionArea > 0 else { return 0 }
        let unionArea = a.width * a.height + b.width * b.height - intersectionArea
        guard unionArea > 0 else { return 0 }
        return intersectionArea / unionArea
    }

    /// 文本比较前的归一化：去首尾空白、转小写、去首尾标点（OCR 常把标点粘在词上）。
    /// 与 `DatasetTruth.normalize` 共用同一实现，避免真值筛选与匹配用的归一化口径分叉。
    static func normalize(_ text: String) -> String {
        DatasetTruth.normalize(text)
    }

    /// 一一对应的贪心匹配数：每个预测词最多命中一个真值词。
    /// `unknown` 的真值词表示未人工核对，直接跳过，不进分母也不参与匹配。
    static func matchCount(predicted: [WordToken], truth: [GroundTruthWord]) -> Int {
        let verifiedTruth = truth.filter { DatasetTruth.isVerified($0.text) }
        var used = Array(repeating: false, count: verifiedTruth.count)
        var matches = 0

        for token in predicted {
            let tokenText = normalize(token.text)
            guard !tokenText.isEmpty else { continue }

            var bestIndex: Int?
            var bestIoU: CGFloat = iouThreshold
            for (index, candidate) in verifiedTruth.enumerated() where !used[index] {
                guard normalize(candidate.text) == tokenText else { continue }
                let value = iou(token.boundingBox, candidate.box.cgRect)
                if value >= bestIoU {
                    bestIoU = value
                    bestIndex = index
                }
            }
            if let hit = bestIndex {
                used[hit] = true
                matches += 1
            }
        }
        return matches
    }

    /// 已人工核对的真值词数，用作召回率分母（与 `matchCount` 的匹配范围一致）。
    static func verifiedWordCount(_ truth: [GroundTruthWord]) -> Int {
        truth.filter { DatasetTruth.isVerified($0.text) }.count
    }

    struct PredictedLine {
        let text: String
        let box: CGRect
    }

    /// 把词元按垂直位置聚成行，行内按 x 排序后拼成文本。
    static func groupIntoLines(_ tokens: [WordToken]) -> [PredictedLine] {
        let sorted = tokens.sorted {
            if abs($0.boundingBox.midY - $1.boundingBox.midY) > 1e-6 {
                return $0.boundingBox.midY < $1.boundingBox.midY
            }
            return $0.boundingBox.minX < $1.boundingBox.minX
        }

        var rows: [[WordToken]] = []
        for token in sorted {
            if let last = rows.last, let anchor = last.first {
                let tolerance = max(anchor.boundingBox.height, token.boundingBox.height) * 0.6
                if abs(anchor.boundingBox.midY - token.boundingBox.midY) <= tolerance {
                    rows[rows.count - 1].append(token)
                    continue
                }
            }
            rows.append([token])
        }

        return rows.compactMap { row in
            let ordered = row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
            guard !ordered.isEmpty else { return nil }
            let text = ordered.map(\.text).joined(separator: " ")
            let box = ordered.dropFirst().reduce(ordered[0].boundingBox) { $0.union($1.boundingBox) }
            return PredictedLine(text: text, box: box)
        }
    }

    struct CERResult {
        let distance: Int
        let characters: Int

        var rate: Double {
            characters > 0 ? Double(distance) / Double(characters) : 0
        }
    }

    /// 行级 CER：每条真值行配一条纵向最近的行，累加编辑距离后除以真值字符总数。
    /// `unknown` 行表示未人工核对，跳过：不计字符数，也不计距离。
    static func characterErrorRate(
        predicted: [PredictedLine],
        truth: [GroundTruthLine]
    ) -> CERResult {
        var distance = 0
        var characters = 0

        for line in truth where DatasetTruth.isVerified(line.text) {
            let targetY = line.box.y + line.box.height / 2
            let nearest = predicted.min {
                abs(Double($0.box.midY) - targetY) < abs(Double($1.box.midY) - targetY)
            }
            characters += line.text.count
            distance += levenshtein(Array(line.text), Array(nearest?.text ?? ""))
        }
        return CERResult(distance: distance, characters: characters)
    }

    /// 标准编辑距离（字符级）。
    static func levenshtein(_ lhs: [Character], _ rhs: [Character]) -> Int {
        if lhs.isEmpty { return rhs.count }
        if rhs.isEmpty { return lhs.count }

        var previous = Array(0...rhs.count)
        for (i, left) in lhs.enumerated() {
            var current = [i + 1]
            current.reserveCapacity(rhs.count + 1)
            for (j, right) in rhs.enumerated() {
                let cost = left == right ? 0 : 1
                current.append(
                    min(
                        previous[j + 1] + 1,
                        current[j] + 1,
                        previous[j] + cost
                    )
                )
            }
            previous = current
        }
        return previous[rhs.count]
    }
}
