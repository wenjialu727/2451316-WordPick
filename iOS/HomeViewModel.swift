import Combine
import Foundation

/// 拾词 Tab 的状态：本批只有两个占位入口，触发后给出一句占位提示。
@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var placeholderMessage: String?

    private let repository: any WordBookRepository

    init(repository: any WordBookRepository) {
        self.repository = repository
    }

    func capturePhotoTapped() {
        placeholderMessage = "拍照识别将在 C2 批次接入"
    }

    func importFromLibraryTapped() {
        placeholderMessage = "相册导入将在 C2 批次接入"
    }
}
