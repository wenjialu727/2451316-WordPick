import Foundation

/// Composition root：集中创建仓库、调度器与标注服务，并注入各 Tab 的 ViewModel。
/// App target 直接编译 `Sources/WordPickCore` 与 `Sources/WordPickVision` 的同一份源码，因此无需 import。
enum AppDependencies {
    static let wordBookRepository: any WordBookRepository = InMemoryWordBookRepository()
    static let reviewScheduler: any ReviewScheduler = FixedIntervalReviewScheduler()

    /// App 端通过 `Bundle.main` 加载 Core 发布资源；SwiftPM 直编译模型下 `VocabResourceLoader.moduleBundle`
    /// 受 `#if SWIFT_PACKAGE` 保护，Xcode Resources phase 里实际位置由 VocabResourceLoader 三路回退兜底。
    private static let vocabulary: VocabularyIndex? = {
        try? VocabularyIndex(bundle: Bundle.main)
    }()

    /// 组合顺序由 `RuleLemmatizer` 内置：来源映射 → 直接命中 → NLTagger → 规则候选。
    /// VocabularyIndex 加载失败时回退纯规则实现。
    private static let lemmatizer: (any Lemmatizer)? = {
        guard let vocabulary else { return nil }
        let platform = NLTaggerLemmatizer(vocabulary: vocabulary)
        return RuleLemmatizer(vocabulary: vocabulary, platform: platform)
    }()

    private static let markingService: VocabMarkingService? = {
        guard let vocabulary, let lemmatizer else { return nil }
        return VocabMarkingService(vocabulary: vocabulary, lemmatizer: lemmatizer)
    }()

    @MainActor
    static func makeHomeModel() -> HomeViewModel {
        HomeViewModel(
            repository: wordBookRepository,
            markingService: markingService,
            seedImagePath: seedImagePath()
        )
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
