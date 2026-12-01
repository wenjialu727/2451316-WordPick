import Combine
import Foundation

/// 复习 Tab 的状态：驱动复习会话（正面 / 反面 / 自评 / 统计）。
/// 调度计算全部在 Core 的 `ReviewSession`，这里只负责取数、写回与发布。
@MainActor
final class ReviewViewModel: ObservableObject {
    @Published private(set) var phase: ReviewSession.Phase = .finished
    @Published private(set) var current: WordEntry?
    @Published private(set) var summary: ReviewSession.Summary?
    @Published private(set) var dueCount = 0
    @Published private(set) var isActive = false

    private let repository: any WordBookRepository
    private let scheduler: any ReviewScheduler
    private let speech: any SpeechService
    private let queueBuilder = ReviewQueueBuilder()

    private var session: ReviewSession?
    private var entries: [WordEntry] = []

    init(repository: any WordBookRepository, scheduler: any ReviewScheduler, speech: any SpeechService) {
        self.repository = repository
        self.scheduler = scheduler
        self.speech = speech
    }

    func refresh() async {
        entries = await repository.allEntries()
        dueCount = queueBuilder.dueEntries(entries, now: Date()).count
    }

    /// 只复习到期词；没有到期词时保持空态，由随机入口兜底。
    func start() async {
        entries = await repository.allEntries()
        let due = queueBuilder.dueEntries(entries, now: Date())
        dueCount = due.count
        guard !due.isEmpty else { return }
        begin(with: due)
    }

    /// 摇一摇与「随机复习」按钮共用入口；无到期词时回退到全量随机一条。
    func startRandom() async {
        entries = await repository.allEntries()
        guard let picked = entries.randomElement() else { return }
        begin(with: [picked])
    }

    func reveal() {
        guard var working = session else { return }
        working.reveal()
        session = working
        publish()
    }

    func rate(_ rating: ReviewRating) async {
        guard var working = session else { return }
        guard let advance = working.rate(rating, now: Date()) else { return }
        session = working
        try? await repository.update(advance.entry)
        publish()
    }

    func speakCurrent() {
        guard let current else { return }
        speech.speak(current.lemma)
    }

    /// 会话结束页返回入口；结束后刷新到期数量。
    func finish() async {
        session = nil
        isActive = false
        current = nil
        phase = .finished
        await refresh()
    }

    private func begin(with queued: [WordEntry]) {
        session = ReviewSession(entries: queued, scheduler: scheduler)
        summary = nil
        isActive = true
        publish()
    }

    private func publish() {
        phase = session?.phase ?? .finished
        current = session?.current
        summary = session?.summary
    }
}
