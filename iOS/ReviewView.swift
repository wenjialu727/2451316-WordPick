import SwiftUI

/// 复习 Tab：占位入口。
struct ReviewView: View {
    @ObservedObject var model: ReviewViewModel

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("复习待接入", systemImage: "clock.arrow.circlepath")
            } description: {
                Text("间隔复习排程将在后续批次实现")
            } actions: {
                Button("开始复习") {
                    model.startReviewTapped()
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("startReviewButton")
            }
            .navigationTitle("复习")
            .overlay(alignment: .bottom) {
                if let message = model.placeholderMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 12)
                        .accessibilityIdentifier("reviewPlaceholderMessage")
                }
            }
        }
    }
}
