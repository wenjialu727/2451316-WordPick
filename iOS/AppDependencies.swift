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

    private static let dictionary: DictionaryService? = {
        try? DictionaryService(bundle: Bundle.main)
    }()

    /// 离线讲解；资源异常时退化到空词典，仍返回结构合法的降级结果。
    private static let offlineTutor: any TutorService = {
        guard let vocabulary, let lemmatizer, let dictionary else {
            return OfflineTutorService(
                lemmatizer: RuleLemmatizer(vocabulary: VocabularyIndex(basic: [])),
                dictionary: DictionaryService(entries: [])
            )
        }
        return OfflineTutorService(lemmatizer: lemmatizer, dictionary: dictionary)
    }()

    /// 有 key → 在线优先、失败降级离线；无 key → 直接离线，不发起网络请求。
    private static let tutorService: any TutorService = {
        guard let configuration = TutorConfiguration.resolve() else { return offlineTutor }
        return FallbackTutorService(
            primary: DeepSeekTutorService(apiKey: configuration.apiKey),
            fallback: offlineTutor
        )
    }()

    /// 讲解缓存：落盘实现让断网演示仍能命中此前的在线讲解。
    /// 目录不可写时 `DiskExplanationCache` 内部静默失败，只损失命中机会，不影响讲解。
    private static let explanationCache: any ExplanationCache = DiskExplanationCache()

    /// 发音与摇一摇是所有 Tab 共享的横切依赖。
    static let speechService: any SpeechService = SpeechSynthesizerService()

    @MainActor
    static func makeShakeObserver() -> MotionShakeObserver {
        MotionShakeObserver()
    }

    @MainActor
    static func makeHomeModel() -> HomeViewModel {
        HomeViewModel(
            repository: wordBookRepository,
            markingService: markingService,
            tutorService: tutorService,
            cache: explanationCache,
            intake: WordBookIntake(dictionary: dictionary),
            seedImagePath: seedImagePath()
        )
    }

    @MainActor
    static func makeWordBookModel() -> WordBookViewModel {
        WordBookViewModel(repository: wordBookRepository, speech: speechService)
    }

    @MainActor
    static func makeReviewModel() -> ReviewViewModel {
        ReviewViewModel(
            repository: wordBookRepository,
            scheduler: reviewScheduler,
            speech: speechService
        )
    }

    /// `--uitest-seed-wordbook` 时预置 3 个词，仅在生词本为空时写入；正常启动不预置。
    /// 释义与音标取自离线词典，缺失留空，不编造。
    @MainActor
    static func seedWordBookIfRequested(arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard arguments.contains("--uitest-seed-wordbook") else { return }
        guard await wordBookRepository.allEntries().isEmpty else { return }

        let now = Date()
        let seeds: [(lemma: String, band: WordBand, state: ReviewState)] = [
            ("abandon", .cet4, .new),
            ("inconsequence", .cet6, .learning),
            ("nite", .basic, .mastered),
        ]
        for seed in seeds {
            let lookup = dictionary?.lookup(seed.lemma)
            let entry = WordEntry(
                lemma: seed.lemma,
                surfaceForm: seed.lemma,
                band: seed.band,
                phonetic: lookup?.phonetic ?? "",
                meanings: lookup?.chineseMeanings ?? [],
                source: "uitest",
                addedAt: now,
                reviewState: seed.state,
                nextReviewAt: now.addingTimeInterval(-86_400)
            )
            try? await wordBookRepository.add(entry)
        }
    }

    /// 解析 `--uitest-seed-image <绝对路径>`，供 UI 测试与演示注入确定性样本图。
    static func seedImagePath(arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard let index = arguments.firstIndex(of: "--uitest-seed-image"),
              index + 1 < arguments.count else { return nil }
        let path = arguments[index + 1]
        return path.isEmpty ? nil : path
    }
}
