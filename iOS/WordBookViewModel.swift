import Combine
import Foundation

/// 生词本 Tab 的状态：从仓库读取词条，驱动空态与计数。
@MainActor
final class WordBookViewModel: ObservableObject {
    @Published private(set) var entries: [WordEntry] = []
    @Published private(set) var isLoading = false

    private let repository: any WordBookRepository

    init(repository: any WordBookRepository) {
        self.repository = repository
    }

    var isEmpty: Bool {
        entries.isEmpty
    }

    var count: Int {
        entries.count
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        entries = await repository.allEntries()
    }
}
