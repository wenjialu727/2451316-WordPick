import Foundation

/// 生词本仓库的错误。
public enum WordBookRepositoryError: Error, Equatable, Sendable {
    case duplicateEntry(UUID)
    case entryNotFound(UUID)
}

/// 生词本仓库契约：增、改、查。实现可为内存或持久化，调用方只依赖协议。
public protocol WordBookRepository: Sendable {
    /// 全部词条，按添加顺序返回。
    func allEntries() async -> [WordEntry]
    /// 按标识符查询单个词条，不存在时返回 nil。
    func entry(id: UUID) async -> WordEntry?
    /// 新增词条；标识符已存在时抛出 `duplicateEntry`。
    func add(_ entry: WordEntry) async throws
    /// 更新已有词条；标识符不存在时抛出 `entryNotFound`。
    func update(_ entry: WordEntry) async throws
    /// 删除已有词条；标识符不存在时抛出 `entryNotFound`。
    func delete(id: UUID) async throws
}
