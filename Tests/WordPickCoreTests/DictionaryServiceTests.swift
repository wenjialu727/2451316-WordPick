import XCTest
@testable import WordPickCore

final class DictionaryServiceTests: XCTestCase {
    private struct FixtureEntry: Decodable {
        let lemma: String?
        let phonetic: String?
        let partOfSpeech: String?
        let chineseMeanings: [String]?
        let englishMeanings: [String]?
    }

    private func fixtureService(named name: String = "dictionary-fixture") throws -> DictionaryService {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: name,
            withExtension: "json",
            subdirectory: "Fixtures"
        ))
        let stored = try JSONDecoder().decode([String: FixtureEntry].self, from: Data(contentsOf: url))
        return DictionaryService(entries: stored.map { key, value in
            OfflineDictionaryEntry(
                lemma: value.lemma ?? key,
                phonetic: value.phonetic ?? "",
                partOfSpeech: value.partOfSpeech ?? "",
                chineseMeanings: value.chineseMeanings ?? [],
                englishMeanings: value.englishMeanings ?? []
            )
        })
    }

    // 来源：Tests/.../Fixtures/ecdict.mini.csv 第 26 行（上游同 commit 的 ecdict.mini.csv）。
    func testRealMiniSourceFieldsAndASCIICaseInsensitiveLookup() throws {
        let service = try fixtureService()
        let lower = try XCTUnwrap(service.lookup("inconsequence"))
        let capitalized = try XCTUnwrap(service.lookup("InConSequence"))
        XCTAssertEqual(lower, capitalized)
        XCTAssertEqual(lower.lemma, "inconsequence")
        XCTAssertEqual(lower.phonetic, "in'kɒnsikwәns")
        XCTAssertEqual(lower.partOfSpeech, "")
        XCTAssertEqual(lower.chineseMeanings, ["n. 不合理, 矛盾, 不切题"])
        XCTAssertEqual(lower.englishMeanings, ["n. having no important effects or influence"])
    }

    // 来源：ecdict.mini.csv 第 28 行；definition 为空，因此英文释义必须保持空数组。
    func testMissingEnglishDefinitionStaysEmpty() throws {
        let entry = try XCTUnwrap(fixtureService().lookup("NITE"))
        XCTAssertEqual(entry.phonetic, "nait")
        XCTAssertEqual(entry.chineseMeanings, ["n. 夜间（等于night）"])
        XCTAssertEqual(entry.englishMeanings, [])
    }

    func testMissingJSONFieldsDecodeAsEmptyWithoutFabrication() throws {
        let service = try fixtureService(named: "dictionary-missing-fields")
        let entry = try XCTUnwrap(service.lookup("inconsequence"))
        XCTAssertEqual(entry.phonetic, "")
        XCTAssertEqual(entry.partOfSpeech, "")
        XCTAssertEqual(entry.chineseMeanings, [])
        XCTAssertEqual(entry.englishMeanings, [])
    }

    func testUnlistedLookupIsEmptyAndRepeatedLookupIsIdentical() throws {
        let service = try fixtureService()
        XCTAssertNil(service.lookup("not-bundled"))
        XCTAssertEqual(service.lookup("inconsequent"), service.lookup("INCONSEQUENT"))
        XCTAssertEqual(service.lookup("inconsequent"), service.lookup("inconsequent"))
    }

    // 使用第 26 行真实释义构造重复输入，验证服务层仍保持稳定去重。
    func testMeaningOrderAndStableDeduplication() throws {
        let source = try XCTUnwrap(fixtureService().lookup("inconsequence"))
        let entry = OfflineDictionaryEntry(
            lemma: source.lemma,
            phonetic: source.phonetic,
            partOfSpeech: source.partOfSpeech,
            chineseMeanings: source.chineseMeanings + source.chineseMeanings,
            englishMeanings: source.englishMeanings + ["n. having no important effects or influence"]
        )
        let service = DictionaryService(entries: [entry])
        XCTAssertEqual(service.lookup("inconsequence")?.chineseMeanings, source.chineseMeanings)
        XCTAssertEqual(service.lookup("inconsequence")?.englishMeanings, source.englishMeanings)
    }

    func testRealBundledResourcesLoadThroughExplicitModuleBundle() throws {
        let bundle = VocabResourceLoader.moduleBundle
        let service = try DictionaryService(bundle: bundle)
        let vocabulary = try VocabularyIndex(bundle: bundle)
        XCTAssertFalse(service.isEmpty)
        XCTAssertEqual(vocabulary.basic.count, 2_800)
        XCTAssertEqual(vocabulary.bands[.c2], Set<String>())
        let word = try XCTUnwrap(vocabulary.basic.sorted().first)
        XCTAssertEqual(service.lookup(word.uppercased())?.lemma, word)
        XCTAssertEqual(service.lookup(word), service.lookup(word))
    }
}
