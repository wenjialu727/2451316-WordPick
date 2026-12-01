import XCTest
@testable import WordPickCore

final class LemmatizerTests: XCTestCase {
    private func makeIndex(lemmas: [String: String] = [:]) -> VocabularyIndex {
        VocabularyIndex(
            basic: ["city", "box", "play", "run", "make", "red", "go", "known", "mother-in-law", "don't"],
            lemmas: lemmas
        )
    }

    func testNormalizationHandlesCaseAndSurroundingPunctuation() {
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex())
        XCTAssertEqual(lemmatizer.lemma(for: "  Cities. "), "city")
        XCTAssertEqual(lemmatizer.lemma(for: "MOTHER-IN-LAW!"), "mother-in-law")
        XCTAssertEqual(lemmatizer.lemma(for: "Don't?"), "don't")
    }

    func testKnownBaseFormIsNotOverStemmed() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "red"), "red")
    }

    func testVerifiedIrregularSourceMappingTakesPrecedence() {
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex(lemmas: ["went": "go"]))
        XCTAssertEqual(lemmatizer.lemma(for: "Went."), "go")
    }

    func testIesRuleReturnsVerifiedYEndingLemma() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "cities"), "city")
    }

    func testEsRuleReturnsVerifiedBaseLemma() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "boxes"), "box")
    }

    func testEdRuleReturnsVerifiedBaseLemma() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "played"), "play")
    }

    func testIngRuleRemovesDoubleConsonant() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "running"), "run")
    }

    func testIngRuleRestoresSilentE() {
        XCTAssertEqual(RuleLemmatizer(vocabulary: makeIndex()).lemma(for: "making"), "make")
    }

    func testUnknownFormFallsBackWithoutUnverifiedStemming() {
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex())
        XCTAssertEqual(lemmatizer.lemma(for: "Flooped."), "flooped")
        XCTAssertEqual(lemmatizer.lemma(for: "flooped"), lemmatizer.lemma(for: "flooped"))
    }

    func testEmptyPlatformResultUsesRuleFallback() {
        let platform = StubLemmatizer(result: "")
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex(), platform: platform)
        XCTAssertEqual(lemmatizer.lemma(for: "Played."), "play")
        XCTAssertEqual(platform.inputs, ["played"])
    }

    func testUnverifiedPlatformResultUsesRuleFallback() {
        let platform = StubLemmatizer(result: "not-in-vocabulary")
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex(), platform: platform)
        XCTAssertEqual(lemmatizer.lemma(for: "running"), "run")
    }

    func testVerifiedPlatformResultIsAccepted() {
        let platform = StubLemmatizer(result: "Known")
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex(), platform: platform)
        XCTAssertEqual(lemmatizer.lemma(for: "unlisted"), "known")
    }

    func testUnverifiedSourceTargetIsIgnored() {
        let lemmatizer = RuleLemmatizer(vocabulary: makeIndex(lemmas: ["went": "absent"]))
        XCTAssertEqual(lemmatizer.lemma(for: "went"), "went")
    }

    func testRuleCandidateOrderIsFixed() {
        XCTAssertEqual(RuleLemmatizer.ruleCandidates(for: "cities"), ["city", "citi", "citie"])
        XCTAssertEqual(RuleLemmatizer.ruleCandidates(for: "boxes"), ["box", "boxe"])
        XCTAssertEqual(RuleLemmatizer.ruleCandidates(for: "played"), ["play", "playe"])
        XCTAssertEqual(RuleLemmatizer.ruleCandidates(for: "running"), ["runn", "run", "runne"])
        XCTAssertEqual(RuleLemmatizer.ruleCandidates(for: "making"), ["mak", "make"])
    }
}

/// 测试替身需记录调用入参，故为引用类型；每个测试方法独占实例且仅在单线程内使用，
/// 因此对编译器的 Sendable 要求做 `@unchecked` 声明。
private final class StubLemmatizer: Lemmatizer, @unchecked Sendable {
    let result: String
    private(set) var inputs: [String] = []

    init(result: String) {
        self.result = result
    }

    func lemma(for surfaceForm: String) -> String {
        inputs.append(surfaceForm)
        return result
    }
}
