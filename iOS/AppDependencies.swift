import Foundation

/// Composition root：集中创建仓库与调度器，并注入各 Tab 的 ViewModel。
/// App target 直接编译 `Sources/WordPickCore` 的同一份源码，因此这里无需 import。
enum AppDependencies {
    static let wordBookRepository: any WordBookRepository = InMemoryWordBookRepository()
    static let reviewScheduler: any ReviewScheduler = FixedIntervalReviewScheduler()

    @MainActor
    static func makeHomeModel() -> HomeViewModel {
        HomeViewModel(repository: wordBookRepository)
    }

    @MainActor
    static func makeWordBookModel() -> WordBookViewModel {
        WordBookViewModel(repository: wordBookRepository)
    }

    @MainActor
    static func makeReviewModel() -> ReviewViewModel {
        ReviewViewModel(repository: wordBookRepository, scheduler: reviewScheduler)
    }
}
