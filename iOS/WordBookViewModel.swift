import Combine
import Foundation

/// 生词本 Tab 的状态：读取仓库、驱动空态与列表，发音走 `SpeechService` 协议。
@MainActor
final class WordBookViewModel: ObservableObject {
    @Published private(set) var entries: [WordEntry] = []
    @Published private(set) var isLoading = false

    private let repository: any WordBookRepository
    private let speech: any SpeechService

    init(repository: any WordBookRepository, speech: any SpeechService) {
        self.repository = repository
        self.speech = speech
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
            .sorted { $0.addedAt > $1.addedAt }
    }

    func speak(_ entry: WordEntry) {
        speech.speak(entry.lemma)
    }

    /// 删除单条；仓库不存在该标识符时忽略错误并刷新，界面不会卡在旧状态。
    func delete(_ entry: WordEntry) async {
        try? await repository.delete(id: entry.id)
        await load()
    }
}

extension WordBand {
    /// 徽标文案；颜色只是辅助，文字本身可读。
    var displayName: String {
        switch self {
        case .basic: return "基础"
        case .cet4: return "CET4"
        case .cet6: return "CET6"
        case .ielts: return "IELTS"
        case .c2: return "C2"
        case .unknown: return "未分级"
        }
    }
}

extension ReviewState {
    var displayName: String {
        switch self {
        case .new: return "新词"
        case .learning: return "学习中"
        case .mastered: return "已掌握"
        }
    }
}
