import PhotosUI
import SwiftUI

/// 拾词 Tab：两个采集入口 + 识别进度 + 词框 overlay 结果。
struct HomeView: View {
    @ObservedObject var model: HomeViewModel
    @State private var isShowingLibrary = false
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("拾词")
        }
        .photosPicker(isPresented: $isShowingLibrary, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    model.handlePickedImageData(data)
                } else {
                    model.reportLibraryFailure()
                }
                pickerItem = nil
            }
        }
        .fullScreenCover(isPresented: $model.isShowingCamera) {
            CameraCaptureView(
                onCapture: { data in model.handleCapturedImageData(data) },
                onCancel: { model.cancelCamera() },
                onFailure: { message in model.reportCameraFailure(message) }
            )
            .ignoresSafeArea()
        }
        .alert("相机不可用", isPresented: noticeBinding) {
            Button("好", role: .cancel) { model.dismissNotice() }
        } message: {
            Text(model.notice ?? "")
        }
        .onAppear { model.onAppear() }
    }

    private var noticeBinding: Binding<Bool> {
        Binding(
            get: { model.notice != nil },
            set: { if !$0 { model.dismissNotice() } }
        )
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .capturing:
            idleContent
        case .cropping:
            progressContent(title: "正在矫正页面…")
        case .recognizing:
            progressContent(title: "正在识别文字…")
        case .done:
            resultContent
        case .failed(let message):
            failureContent(message: message)
        }
    }

    private var idleContent: some View {
        VStack(spacing: 20) {
            ContentUnavailableView {
                Label("拍下英语文章", systemImage: "text.viewfinder")
            } description: {
                Text("拍照或从相册导入文章页，识别后以词为单位展示")
            }

            VStack(spacing: 12) {
                Button {
                    model.capturePhotoTapped()
                } label: {
                    Label("拍照识别", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("captureButton")

                Button {
                    isShowingLibrary = true
                } label: {
                    Label("相册导入", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityIdentifier("importButton")
            }
            .padding(.horizontal)

            Spacer()
        }
    }

    private func progressContent(title: String) -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text(title)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("recognitionStatus")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    if let image = model.croppedImage {
                        WordOverlayView(
                            image: image,
                            tokens: model.markedTokens,
                            highlightedIndices: model.highlightedTokenIndices,
                            onSelectToken: { model.selectSentence(containingTokenIndex: $0) }
                        )
                        .frame(maxHeight: 260)
                        .padding(.horizontal)
                    }

                    HStack(spacing: 12) {
                        Text("识别到 \(model.tokens.count) 个词")
                            .accessibilityIdentifier("recognitionSummary")
                        Text("词框 \(model.tokens.count) 个")
                            .accessibilityIdentifier("overlayWordCount")
                        Text("生词 \(model.newWordCount) 个")
                            .accessibilityIdentifier("newWordSummary")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                    tutorSection

                    Button {
                        Task { await model.addSelectedSentenceToWordBook() }
                    } label: {
                        Label("加入生词本", systemImage: "book.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(!model.canAddToWordBook)
                    .accessibilityIdentifier("addToWordBookButton")

                    if let notice = model.addedCountNotice {
                        Text(notice)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("addedCountNotice")
                    }

                    Button("重新识别") {
                        model.reset()
                    }
                    .accessibilityIdentifier("retakeButton")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            // 讲解开始时把讲解区滚入视野，避免卡片出现在屏幕外。
            .onChange(of: model.tutor.state) { _, state in
                guard case .idle = state else {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(Self.tutorAnchor, anchor: .top)
                    }
                    return
                }
            }
        }
    }

    private static let tutorAnchor = "tutorSection"

    @ViewBuilder
    private var tutorSection: some View {
        TutorSectionView(tutor: model.tutor, sentence: model.selectedSentenceText)
            .padding(.horizontal)
            .id(Self.tutorAnchor)
    }

    private func failureContent(message: String) -> some View {
        ContentUnavailableView {
            Label("识别失败", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("重试") {
                model.retry()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("retryButton")

            Button("返回") {
                model.reset()
            }
            .accessibilityIdentifier("backToIdleButton")
        }
    }
}
