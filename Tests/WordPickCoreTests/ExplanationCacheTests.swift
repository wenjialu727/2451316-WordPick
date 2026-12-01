import XCTest
@testable import WordPickCore

final class ExplanationCacheTests: XCTestCase {
    private func explanation(_ source: ExplanationSource = .online) -> Explanation {
        Explanation(
            conversationId: UUID(),
            grammarPoints: [GrammarPoint(title: "定语从句", detail: "which 引导非限制性定语从句")],
            semanticReading: "说明作者的判断",
            difficultWords: [DifficultWord(word: "inconsequence", meaning: "n. 不合理, 矛盾, 不切题")],
            source: source
        )
    }

    private func key(sentence: String = "Inconsequence matters.", provider: String = "deepseek") -> ExplanationCacheKey {
        ExplanationCacheKey(sentence: sentence, provider: provider)
    }

    func testCacheMissReturnsNil() async {
        let cache = InMemoryExplanationCache()
        let cached = await cache.cached(for: key())
        XCTAssertNil(cached)
    }

    func testStoredExplanationIsReturned() async {
        let cache = InMemoryExplanationCache()
        let stored = explanation()
        await cache.store(stored, for: key())
        let cached = await cache.cached(for: key())
        XCTAssertEqual(cached, Optional(stored))
    }

    func testStoringSameKeyOverwritesPreviousValue() async {
        let cache = InMemoryExplanationCache()
        let first = explanation(.online)
        let second = explanation(.offlineFallback)
        await cache.store(first, for: key())
        await cache.store(second, for: key())
        let cached = await cache.cached(for: key())
        XCTAssertEqual(cached, Optional(second))
    }

    func testDifferentSentenceOrProviderIsASeparateKey() async {
        let cache = InMemoryExplanationCache()
        await cache.store(explanation(), for: key())

        let otherSentence = await cache.cached(for: key(sentence: "Another sentence."))
        let otherProvider = await cache.cached(for: key(provider: "offline"))
        XCTAssertNil(otherSentence)
        XCTAssertNil(otherProvider)
    }

    func testFingerprintIsStableForSameText() {
        XCTAssertEqual(
            ExplanationCacheKey.fingerprint(of: "Inconsequence matters."),
            ExplanationCacheKey.fingerprint(of: "Inconsequence matters.")
        )
        XCTAssertNotEqual(
            ExplanationCacheKey.fingerprint(of: "a"),
            ExplanationCacheKey.fingerprint(of: "b")
        )
    }
}
