import CoreGraphics
import Foundation

/// dataset/ground-truth.json 的结构（由 scripts/dataset/generate_dataset.py 产出）。
struct GroundTruthFile: Decodable {
    let version: Int
    let pageSize: PageSize
    let images: [GroundTruthImage]
}

struct PageSize: Decodable {
    let width: Int
    let height: Int
}

struct GroundTruthImage: Decodable {
    let image: String
    let width: Int
    let height: Int
    let lines: [GroundTruthLine]
    let words: [GroundTruthWord]
}

struct GroundTruthLine: Decodable {
    let text: String
    let box: WordBox
}

struct GroundTruthWord: Decodable {
    let text: String
    let box: WordBox
}

/// 归一化框（左上原点、y 向下）。
struct WordBox: Decodable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}
