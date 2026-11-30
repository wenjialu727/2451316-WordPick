import Combine
import Foundation

/// 复习 Tab 的状态：本批只提供占位入口，不真正开始复习。
@MainActor
final class ReviewViewModel: ObservableObject {
    @Published private(set) var placeholderMessage: String?

    private let repository: any WordBookRepository
    private let scheduler: any ReviewScheduler

    init(repository: any WordBookRepository, scheduler: any ReviewScheduler) {
        self.repository = repository
        self.scheduler = scheduler
    }

    func startReviewTapped() {
        placeholderMessage = "间隔复习将在后续批次接入"
    }
}
