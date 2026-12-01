import XCTest
@testable import WordPickCore

/// 仓库契约：增、改、查，重复添加与未知更新的错误，以及重启不持久化。
final class WordBookRepositoryTests: XCTestCase {

    private func makeEntry(lemma: String = "exacerbate") -> WordEntry {
        WordEntry(
            lemma: lemma,
            surfaceForm: lemma,
            addedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    func testAddThenFetchReturnsEntry() async throws {
        let repository = InMemoryWordBookRepository()
        let entry = makeEntry()

        try await repository.add(entry)

        let fetched = await repository.entry(id: entry.id)
        XCTAssertEqual(fetched, entry)
        let all = await repository.allEntries()
        XCTAssertEqual(all, [entry])
    }

    func testEntriesKeepInsertionOrder() async throws {
        let repository = InMemoryWordBookRepository()
        let first = makeEntry(lemma: "first")
        let second = makeEntry(lemma: "second")

        try await repository.add(first)
        try await repository.add(second)

        let all = await repository.allEntries()
        XCTAssertEqual(all.map(\.id), [first.id, second.id])
    }

    func testUpdateReplacesExistingEntry() async throws {
        let repository = InMemoryWordBookRepository()
        var entry = makeEntry()
        try await repository.add(entry)

        entry.lemma = "exacerbated"
        entry.reviewState = .learning
        try await repository.update(entry)

        let fetched = await repository.entry(id: entry.id)
        XCTAssertEqual(fetched?.lemma, "exacerbated")
        XCTAssertEqual(fetched?.reviewState, .learning)
        let all = await repository.allEntries()
        XCTAssertEqual(all.count, 1)
    }

    func testDuplicateAddThrows() async throws {
        let repository = InMemoryWordBookRepository()
        let entry = makeEntry()
        try await repository.add(entry)

        do {
            try await repository.add(entry)
            XCTFail("Expected duplicateEntry error")
        } catch let error as WordBookRepositoryError {
            XCTAssertEqual(error, .duplicateEntry(entry.id))
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }

    func testUpdateUnknownEntryThrows() async {
        let repository = InMemoryWordBookRepository()
        let missing = makeEntry()

        do {
            try await repository.update(missing)
            XCTFail("Expected entryNotFound error")
        } catch let error as WordBookRepositoryError {
            XCTAssertEqual(error, .entryNotFound(missing.id))
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }

    func testFetchUnknownEntryReturnsNil() async {
        let repository = InMemoryWordBookRepository()
        let fetched = await repository.entry(id: UUID())
        XCTAssertNil(fetched)
    }

    func testFreshInstanceIsEmpty() async throws {
        let repository = InMemoryWordBookRepository()
        try await repository.add(makeEntry())
        let beforeRestart = await repository.allEntries()
        XCTAssertEqual(beforeRestart.count, 1)

        // 新实例模拟进程重启：内存实现不应保留任何词条。
        let restarted = InMemoryWordBookRepository()
        let all = await restarted.allEntries()
        XCTAssertTrue(all.isEmpty)
    }

    func testSeededRepositoryContainsSeedEntries() async {        let first = makeEntry(lemma: "first")
        let second = makeEntry(lemma: "second")
        let repository = InMemoryWordBookRepository(seed: [first, second])
        let all = await repository.allEntries()
        XCTAssertEqual(all.map(\.id), [first.id, second.id])
    }

    func testDeleteRemovesEntry() async throws {
        let repository = InMemoryWordBookRepository()
        let kept = makeEntry(lemma: "kept")
        let removed = makeEntry(lemma: "removed")
        try await repository.add(kept)
        try await repository.add(removed)

        try await repository.delete(id: removed.id)

        let fetched = await repository.entry(id: removed.id)
        XCTAssertNil(fetched)
        let all = await repository.allEntries()
        XCTAssertEqual(all.map(\.id), [kept.id])
    }

    func testDeleteUnknownEntryThrows() async {
        let repository = InMemoryWordBookRepository()
        let missing = makeEntry()

        do {
            try await repository.delete(id: missing.id)
            XCTFail("Expected entryNotFound error")
        } catch let error as WordBookRepositoryError {
            XCTAssertEqual(error, .entryNotFound(missing.id))
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }

    func testAllEntriesNoLongerContainsDeletedEntry() async throws {
        let repository = InMemoryWordBookRepository(seed: [makeEntry(lemma: "alpha"), makeEntry(lemma: "beta")])
        let seed = await repository.allEntries()
        let target = try XCTUnwrap(seed.first)

        try await repository.delete(id: target.id)

        let remaining = await repository.allEntries()
        XCTAssertEqual(remaining.count, 1)
        XCTAssertFalse(remaining.contains { $0.id == target.id })
    }
}
