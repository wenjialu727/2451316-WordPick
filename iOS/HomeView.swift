import SwiftUI

/// 拾词 Tab：两个采集入口占位（拍照识别 / 相册导入）。
struct HomeView: View {
    @ObservedObject var model: HomeViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ContentUnavailableView {
                    Label("拍下英语文章", systemImage: "text.viewfinder")
                } description: {
                    Text("拍照或从相册导入文章页，识别后以词为单位标出生词")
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
                        model.importFromLibraryTapped()
                    } label: {
                        Label("相册导入", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .accessibilityIdentifier("importButton")
                }
                .padding(.horizontal)

                if let message = model.placeholderMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("homePlaceholderMessage")
                }

                Spacer()
            }
            .navigationTitle("拾词")
        }
    }
}
