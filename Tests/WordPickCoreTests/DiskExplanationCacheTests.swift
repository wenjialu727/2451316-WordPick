import XCTest
@testable import WordPickCore

/// 磁盘讲解缓存：写读回环、只存在线结果、损坏容错、目录自建、并发写。
final class DiskExplanationCacheTests: XCTestCase {
    private var temporaryDirectories: [URL] = []

    override func tearDownWithError() throws {
        for directory in temporaryDirectories {
            try? FileManager.default.removeItem(at: directory)
        }
        temporaryDirectories = []
    }

    // MARK: - 脚手架

    private func makeDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WordPickCacheTests-\(UUID().uuidString)", isDirectory: true)
        temporaryDirectories.append(directory)
        return directory
    }

    private func explanation(
        conversationId: UUID = UUID(),
        source: ExplanationSource = .online
    ) -> Explanation {
        Explanation(
            conversationId: conversationId,
            grammarPoints: [GrammarPoint(title: "非限制性定语从句", detail: "which 指代前文整句")],
            semanticReading: "作者强调该结果出人意料",
            difficultWords: [
                DifficultWord(
                    word: "inconsequence",
                    meaning: "n. 不合理, 矛盾, 不切题",
                    phonetic: "ɪnˈkɒnsɪkwəns",
                    partOfSpeech: "n.",
                    band: .cet6
                )
            ],
            source: source
        )
    }

    private func key(
        sentence: String = "Inconsequence matters.",
        provider: String = "deepseek"
    ) -> ExplanationCacheKey {
        ExplanationCacheKey(sentence: sentence, provider: provider)
    }

    // MARK: - 用例

    func testStoreThenReadRoundTrip() async throws {
        let directory = makeDirectory()
        let cache = DiskExplanationCache(directory: directory)
        let stored = explanation()

        await cache.store(stored, for: key())
        let cached = await cache.cached(for: key())

        XCTAssertEqual(cached, stored)
        XCTAssertEqual(cached?.difficultWords.first?.band, .cet6)
        XCTAssertEqual(cached?.difficultWords.first?.phonetic, "ɪnˈkɒnsɪkwəns")
    }

    func testEntryKeepsSentenceTextForManualReview() async throws {
        let directory = makeDirectory()
        let cache = DiskExplanationCache(directory: directory)
        await cache.store(explanation(), for: key(sentence: "The outcome was in consequence surprising."))

        let fileURL = directory.appendingPathComponent(DiskExplanationCache.fileName)
        let data = try Data(contentsOf: fileURL)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("The outcome was in consequence surprising."))
        XCTAssertTrue(text.contains("deepseek"))
    }

    func testNewInstanceReadsPersistedEntry() async {
        let directory = makeDirectory()
        let stored = explanation()
        let writer = DiskExplanationCache(directory: directory)
        await writer.store(stored, for: key())

        let reader = DiskExplanationCache(directory: directory)
        let cached = await reader.cached(for: key())

        XCTAssertEqual(cached, stored)
    }

    func testOfflineFallbackResultIsNotCached() async {
        let directory = makeDirectory()
        let cache = DiskExplanationCache(directory: directory)

        await cache.store(explanation(source: .offlineFallback), for: key())
        let cached = await cache.cached(for: key())

        XCTAssertNil(cached)
        let fileURL = directory.appendingPathComponent(DiskExplanationCache.fileName)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testCorruptedFileIsTreatedAsEmptyAndRecovers() async throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent(DiskExplanationCache.fileName)
        try Data("not json at all".utf8).write(to: fileURL)

        let cache = DiskExplanationCache(directory: directory)
        let cached = await cache.cached(for: key())
        XCTAssertNil(cached)

        let stored = explanation()
        await cache.store(stored, for: key())
        let recovered = await cache.cached(for: key())
        XCTAssertEqual(recovered, stored)
    }

    func testMissingDirectoryIsCreatedOnDemand() async {
        let directory = makeDirectory().appendingPathComponent("nested/deeper", isDirectory: true)
        let cache = DiskExplanationCache(directory: directory)
        let stored = explanation()

        await cache.store(stored, for: key())
        let cached = await cache.cached(for: key())

        XCTAssertEqual(cached, stored)
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path))
    }

    func testConcurrentStoresDoNotCrash() async {
        let directory = makeDirectory()
        let cache = DiskExplanationCache(directory: directory)
        let sentences = (0..<24).map { "Concurrent sentence number \($0)." }

        await withTaskGroup(of: Void.self) { group in
            for sentence in sentences {
                group.addTask {
                    let item = Explanation(
                        conversationId: UUID(),
                        grammarPoints: [],
                        semanticReading: sentence,
                        difficultWords: [],
                        source: .online
                    )
                    await cache.store(item, for: ExplanationCacheKey(sentence: sentence, provider: "deepseek"))
                }
            }
        }

        for sentence in sentences {
            let cached = await cache.cached(for: ExplanationCacheKey(sentence: sentence, provider: "deepseek"))
            XCTAssertEqual(cached?.semanticReading, sentence)
        }
    }
}
