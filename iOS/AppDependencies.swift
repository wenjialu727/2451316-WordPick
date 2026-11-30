import Foundation

/// Composition root：集中创建仓库与调度器，并注入各 Tab 的 ViewModel。
/// App target 直接编译 `Sources/WordPickCore` 与 `Sources/WordPickVision` 的同一份源码，因此无需 import。
enum AppDependencies {
    static let wordBookRepository: any WordBookRepository = InMemoryWordBookRepository()
    static let reviewScheduler: any ReviewScheduler = FixedIntervalReviewScheduler()

    @MainActor
    static func makeHomeModel() -> HomeViewModel {
        HomeViewModel(repository: wordBookRepository, seedImagePath: seedImagePath())
    }

    @MainActor
    static func makeWordBookModel() -> WordBookViewModel {
        WordBookViewModel(repository: wordBookRepository)
    }

    @MainActor
    static func makeReviewModel() -> ReviewViewModel {
        ReviewViewModel(repository: wordBookRepository, scheduler: reviewScheduler)
    }

    /// 解析 `--uitest-seed-image <绝对路径>`，供 UI 测试与演示注入确定性样本图。
    static func seedImagePath(arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard let index = arguments.firstIndex(of: "--uitest-seed-image"),
              index + 1 < arguments.count else { return nil }
        let path = arguments[index + 1]
        return path.isEmpty ? nil : path
    }
}
