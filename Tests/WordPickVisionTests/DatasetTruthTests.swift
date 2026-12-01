import XCTest
@testable import WordPickVision

/// 数据集真值约定：`unknown` 的识别边界（大小写、空白、标点变体）。
final class DatasetTruthTests: XCTestCase {
    func testExactMarkerIsUnverified() {
        XCTAssertFalse(DatasetTruth.isVerified("unknown"))
    }

    func testCaseAndWhitespaceVariantsAreUnverified() {
        XCTAssertFalse(DatasetTruth.isVerified("Unknown"))
        XCTAssertFalse(DatasetTruth.isVerified("  UNKNOWN  "))
        XCTAssertFalse(DatasetTruth.isVerified("unknown."))
    }

    func testSimilarWordsAreStillVerified() {
        XCTAssertTrue(DatasetTruth.isVerified("unknowable"))
        XCTAssertTrue(DatasetTruth.isVerified("unknowns"))
    }

    func testOrdinaryWordsAndEmptyTextAreVerified() {
        XCTAssertTrue(DatasetTruth.isVerified("inconsequence"))
        XCTAssertTrue(DatasetTruth.isVerified(""))
    }

    func testNormalizeTrimsPunctuationAndLowercases() {
        XCTAssertEqual(DatasetTruth.normalize("  Word, "), "word")
        XCTAssertEqual(DatasetTruth.normalize("“Quote”"), "quote")
    }
}
