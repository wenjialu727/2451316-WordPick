import CoreGraphics
import XCTest
@testable import WordPickCore

final class VocabMarkingServiceTests: XCTestCase {
    private func makeIndex() -> VocabularyIndex {
        VocabularyIndex(
            basic: ["base", "shared"],
            bands: [
                .cet4: ["four", "shared", "precedence"],
                .cet6: ["six", "multi", "shared", "precedence"],
                .ielts: ["ielts", "multi", "shared"],
                .c2: ["advanced", "shared"],
            ]
        )
    }

    private func makeService(lemmatizer: (any Lemmatizer)? = nil) -> VocabMarkingService {
        let vocabulary = makeIndex()
        return VocabMarkingService(
            vocabulary: vocabulary,
            lemmatizer: lemmatizer ?? RuleLemmatizer(vocabulary: vocabulary)
        )
    }

    func testBasicMembershipWinsOverEveryExamBand() {
        let result = makeService().mark([WordToken(text: "shared", boundingBox: .zero)])
        XCTAssertEqual(result.markedTokens.first?.band, .basic)
        XCTAssertEqual(result.markedTokens.first?.isNewWord, false)
        XCTAssertEqual(result.newWordCount, 0)
    }

    func testMultipleExamMembershipsUseFixedPrecedence() {
        let result = makeService().mark([
            WordToken(text: "precedence", boundingBox: .zero),
            WordToken(text: "multi", boundingBox: .zero),
        ])
        XCTAssertEqual(result.markedTokens.map(\.band), [.cet4, .cet6])
        XCTAssertEqual(result.markedTokens.map(\.isNewWord), [true, true])
        XCTAssertEqual(result.newWordCount, 2)
    }

    func testAllSixBandsAndNewWordStatistics() {
        let tokens = ["base", "four", "six", "ielts", "advanced", "missing"].map {
            WordToken(text: $0, boundingBox: .zero)
        }
        let result = makeService().mark(tokens)
        XCTAssertEqual(result.markedTokens.map(\.band), [.basic, .cet4, .cet6, .ielts, .c2, .unknown])
        XCTAssertEqual(result.markedTokens.map(\.isNewWord), [false, true, true, true, true, true])
        XCTAssertEqual(result.newWordCount, 5)
    }

    func testTokenOrderTextAndGeometryArePreserved() {
        let firstBox = CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let secondBox = CGRect(x: 0.5, y: 0.6, width: 0.2, height: 0.1)
        let tokens = [
            WordToken(text: "Missing", boundingBox: firstBox),
            WordToken(text: "Base", boundingBox: secondBox),
        ]
        let result = makeService().mark(tokens)
        XCTAssertEqual(result.markedTokens.map(\.text), ["Missing", "Base"])
        XCTAssertEqual(result.markedTokens.map(\.lemma), ["missing", "base"])
        XCTAssertEqual(result.markedTokens.map(\.boundingBox), [firstBox, secondBox])
        XCTAssertEqual(result.markedTokens.map(\.token), tokens)
    }

    func testEmptyInputProducesEmptyAnnotationsAndZeroCount() {
        let result = makeService().mark([])
        XCTAssertEqual(result, VocabMarkingResult(markedTokens: []))
        XCTAssertEqual(result.newWordCount, 0)
    }

    func testInjectedLemmatizerControlsDownstreamLookup() {
        let service = makeService(lemmatizer: MappingLemmatizer(mapping: ["surface": "base"]))
        let result = service.mark([WordToken(text: "surface", boundingBox: .zero)])
        XCTAssertEqual(result.markedTokens.first?.lemma, "base")
        XCTAssertEqual(result.markedTokens.first?.band, .basic)
        XCTAssertEqual(result.newWordCount, 0)
    }
}

private struct MappingLemmatizer: Lemmatizer {
    let mapping: [String: String]

    func lemma(for surfaceForm: String) -> String {
        mapping[surfaceForm] ?? surfaceForm
    }
}
