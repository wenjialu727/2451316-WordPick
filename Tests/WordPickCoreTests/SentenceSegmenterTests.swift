import CoreGraphics
import XCTest
@testable import WordPickCore

final class SentenceSegmenterTests: XCTestCase {
    private let segmenter = SentenceSegmenter()

    private func token(
        _ text: String,
        x: CGFloat,
        y: CGFloat,
        width: CGFloat = 0.1,
        height: CGFloat = 0.02
    ) -> WordToken {
        WordToken(text: text, boundingBox: CGRect(x: x, y: y, width: width, height: height))
    }

    func testSingleLineIsOneSentenceInReadingOrder() {
        let tokens = [
            token("The", x: 0.10, y: 0.10),
            token("cat", x: 0.25, y: 0.10),
            token("sat.", x: 0.40, y: 0.10),
        ]
        let sentences = segmenter.sentences(from: tokens)
        XCTAssertEqual(sentences.count, 1)
        XCTAssertEqual(sentences.first?.text, "The cat sat.")
        XCTAssertEqual(sentences.first?.tokenIndices, [0, 1, 2])
    }

    func testSentenceContinuesAcrossLines() {
        let tokens = [
            token("The", x: 0.10, y: 0.10),
            token("cat", x: 0.25, y: 0.10),
            token("sat", x: 0.10, y: 0.14),
            token("down.", x: 0.25, y: 0.14),
        ]
        let sentences = segmenter.sentences(from: tokens)
        XCTAssertEqual(sentences.count, 1)
        XCTAssertEqual(sentences.first?.text, "The cat sat down.")
    }

    func testTerminalPunctuationSplitsSentencesAndIsKept() {
        let tokens = [
            token("Hello", x: 0.10, y: 0.10),
            token("world.", x: 0.25, y: 0.10),
            token("How", x: 0.45, y: 0.14),
            token("are", x: 0.55, y: 0.14),
            token("you?", x: 0.65, y: 0.14),
            token("Really?\"", x: 0.80, y: 0.14),
        ]
        let sentences = segmenter.sentences(from: tokens)
        XCTAssertEqual(sentences.map(\.text), ["Hello world.", "How are you?", "Really?\""])
    }

    func testTokenIndicesReproduceSentenceText() {
        let tokens = [
            token("First", x: 0.10, y: 0.10),
            token("sentence.", x: 0.25, y: 0.10),
            token("Second", x: 0.10, y: 0.14),
            token("one!", x: 0.25, y: 0.14),
        ]
        for sentence in segmenter.sentences(from: tokens) {
            let rebuilt = sentence.tokenIndices.map { tokens[$0].text }.joined(separator: " ")
            XCTAssertEqual(rebuilt, sentence.text)
        }
    }

    func testEmptyInputYieldsNoSentences() {
        XCTAssertTrue(segmenter.sentences(from: []).isEmpty)
    }
}
