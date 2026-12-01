import Foundation

/// 本批使用的内存实现。数据只保存在进程内，重启后不保留（后续批次再引入持久化）。
public actor InMemoryWordBookRepository: WordBookRepository {
    private var storage: [UUID: WordEntry]
    private var order: [UUID]

    public init(seed: [WordEntry] = []) {
        var storage: [UUID: WordEntry] = [:]
        var order: [UUID] = []
        for entry in seed where storage[entry.id] == nil {
            storage[entry.id] = entry
            order.append(entry.id)
        }
        self.storage = storage
        self.order = order
    }

    public func allEntries() async -> [WordEntry] {
        order.compactMap { storage[$0] }
    }

    public func entry(id: UUID) async -> WordEntry? {
        storage[id]
    }

    public func add(_ entry: WordEntry) async throws {
        guard storage[entry.id] == nil else {
            throw WordBookRepositoryError.duplicateEntry(entry.id)
        }
        storage[entry.id] = entry
        order.append(entry.id)
    }

    public func update(_ entry: WordEntry) async throws {
        guard storage[entry.id] != nil else {
            throw WordBookRepositoryError.entryNotFound(entry.id)
        }
        storage[entry.id] = entry
    }

    public func delete(id: UUID) async throws {
        guard storage[id] != nil else {
            throw WordBookRepositoryError.entryNotFound(id)
        }
        storage[id] = nil
        order.removeAll { $0 == id }
    }
}
