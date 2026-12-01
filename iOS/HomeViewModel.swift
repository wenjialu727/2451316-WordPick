import Combine
import CoreGraphics
import Foundation
import ImageIO
import UIKit

/// 拾词 Tab 的状态机：idle → capturing → cropping → recognizing → done / failed。
/// 业务逻辑（相机可用性、管线编排、图片解码）全部留在 ViewModel，View 只做渲染。
@MainActor
final class HomeViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case capturing
        case cropping
        case recognizing
        case done
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var croppedImage: CGImage?
    @Published private(set) var tokens: [WordToken] = []
    @Published private(set) var markedTokens: [MarkedWordToken] = []
    @Published private(set) var newWordCount: Int = 0
    @Published private(set) var sentences: [Sentence] = []
    @Published private(set) var selectedSentenceIndex: Int?
    @Published private(set) var addedCountNotice: String?
    @Published private(set) var notice: String?
    @Published var isShowingCamera = false

    /// 讲句子模型；View 只通过它读取状态，不自行拼装讲解逻辑。
    let tutor: TutorViewModel

    private let repository: any WordBookRepository
    private let markingService: VocabMarkingService?
    private let intake: WordBookIntake
    private let seedImagePath: String?
    private var lastSourceImage: CGImage?
    private var didHandleSeed = false

    init(
        repository: any WordBookRepository,
        markingService: VocabMarkingService? = nil,
        tutorService: any TutorService,
        cache: any ExplanationCache = InMemoryExplanationCache(),
        intake: WordBookIntake = WordBookIntake(),
        seedImagePath: String? = nil
    ) {
        self.repository = repository
        self.markingService = markingService
        self.tutor = TutorViewModel(service: tutorService, cache: cache)
        self.intake = intake
        self.seedImagePath = seedImagePath
    }

    var isBusy: Bool {
        state == .cropping || state == .recognizing
    }

    // MARK: - 入口

    /// 调试注入：带 `--uitest-seed-image <路径>` 启动时直接进入识别流程。
    func onAppear() {
        guard !didHandleSeed, let path = seedImagePath else { return }
        didHandleSeed = true
        guard let image = Self.loadCGImage(at: URL(fileURLWithPath: path)) else {
            state = .failed("无法载入样本图")
            return
        }
        recognize(image)
    }

    func capturePhotoTapped() {
        guard !isBusy else { return }

        if CameraSupport.isSimulator || !CameraSupport.hasCameraDevice {
            notice = "当前环境没有可用相机（模拟器），请使用相册导入或样本图"
            return
        }

        switch CameraSupport.authorizationStatus {
        case .authorized:
            state = .capturing
            isShowingCamera = true
        case .notDetermined:
            Task {
                let granted = await CameraSupport.requestAccess()
                if granted {
                    state = .capturing
                    isShowingCamera = true
                } else {
                    notice = "相机权限被拒绝，请到系统设置开启，或改用相册导入"
                }
            }
        default:
            notice = "相机权限被拒绝，请到系统设置开启，或改用相册导入"
        }
    }

    func cancelCamera() {
        isShowingCamera = false
        state = .idle
    }

    func handleCapturedImageData(_ data: Data) {
        isShowingCamera = false
        guard let image = ImageNormalizer.uprightCGImage(from: data) else {
            state = .failed("无法读取照片")
            return
        }
        recognize(image)
    }

    func handlePickedImageData(_ data: Data) {
        guard let image = ImageNormalizer.uprightCGImage(from: data) else {
            state = .failed("无法读取所选图片")
            return
        }
        recognize(image)
    }

    func reportLibraryFailure() {
        state = .failed("无法读取所选图片")
    }

    func reportCameraFailure(_ message: String) {
        isShowingCamera = false
        notice = message
        state = .idle
    }

    func dismissNotice() {
        notice = nil
    }

    func retry() {
        guard let image = lastSourceImage else {
            reset()
            return
        }
        recognize(image)
    }

    func reset() {
        state = .idle
        croppedImage = nil
        tokens = []
        markedTokens = []
        newWordCount = 0
        sentences = []
        selectedSentenceIndex = nil
        addedCountNotice = nil
        tutor.reset()
        lastSourceImage = nil
    }

    // MARK: - 选句

    /// 点中某个词框时选中它所在的句子；未命中任何句子时清空选择。
    func selectSentence(containingTokenIndex tokenIndex: Int) {
        selectedSentenceIndex = sentences.firstIndex { $0.tokenIndices.contains(tokenIndex) }
        addedCountNotice = nil
    }

    var selectedSentenceText: String? {
        guard let index = selectedSentenceIndex, sentences.indices.contains(index) else { return nil }
        return sentences[index].text
    }

    /// 选中句内的词框索引，用于 2pt 外扩高亮环。
    var highlightedTokenIndices: Set<Int> {
        guard let index = selectedSentenceIndex, sentences.indices.contains(index) else { return [] }
        return Set(sentences[index].tokenIndices)
    }

    var canAddToWordBook: Bool {
        selectedSentenceIndex != nil
    }

    // MARK: - 加入生词本

    /// 把选中句内的生词批量加入生词本；选拔与去重在 `WordBookIntake`，此处只做写入。
    func addSelectedSentenceToWordBook() async {
        guard let index = selectedSentenceIndex, sentences.indices.contains(index) else { return }
        let existingLemmas = Set(await repository.allEntries().map(\.lemma))
        let newEntries = intake.entries(
            from: markedTokens,
            sentenceTokenIndices: sentences[index].tokenIndices,
            existingLemmas: existingLemmas
        )
        for entry in newEntries {
            try? await repository.add(entry)
        }
        addedCountNotice = "已加入 \(newEntries.count) 个生词，可在生词本查看"
    }

    // MARK: - 管线

    private func recognize(_ image: CGImage) {
        lastSourceImage = image
        notice = nil
        state = .cropping

        Task {
            let crop = await Task.detached(priority: .userInitiated) {
                DocumentCropper.rectify(image)
            }.value

            croppedImage = crop.image
            state = .recognizing

            do {
                let recognized = try await Task.detached(priority: .userInitiated) {
                    try WordOCR.recognizeWords(in: crop.image)
                }.value
                tokens = recognized

                // 标注在后台执行：OCR 结果可能上百词，标注涉及 bundle 词表查词与 NLTagger 调用。
                if let markingService {
                    let result = await Task.detached(priority: .userInitiated) {
                        markingService.mark(recognized)
                    }.value
                    markedTokens = result.markedTokens
                    newWordCount = result.newWordCount
                } else {
                    // 资源加载失败时所有 token 都当作 unknown 生词，保证 UI 有确定值可展示。
                    markedTokens = recognized.map {
                        MarkedWordToken(token: $0, lemma: $0.text, band: .unknown, isNewWord: true)
                    }
                    newWordCount = recognized.count
                }

                // 句子组装同样在后台完成：纯几何 + 标点规则，无平台依赖。
                // 必须先于 `.done` 发布，否则结果页出现时句子尚未就绪，点词选句会落空。
                let segmented = await Task.detached(priority: .userInitiated) {
                    SentenceSegmenter().sentences(from: recognized)
                }.value
                sentences = segmented
                selectedSentenceIndex = nil

                state = .done
            } catch {
                state = .failed("识别失败，请重试")
            }
        }
    }

    // MARK: - 图片解码

    private static func loadCGImage(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
