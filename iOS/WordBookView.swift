import SwiftUI

/// 生词本 Tab：空态提示 + 当前生词计数。
struct WordBookView: View {
    @ObservedObject var model: WordBookViewModel

    var body: some View {
        NavigationStack {
            Group {
                if model.isEmpty {
                    ContentUnavailableView {
                        Label("生词本为空", systemImage: "book")
                    } description: {
                        Text("在拾词页收集生词后会出现在这里")
                    }
                    .accessibilityIdentifier("wordBookEmptyState")
                } else {
                    List(model.entries) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.lemma)
                                .font(.headline)
                            if !entry.meanings.isEmpty {
                                Text(entry.meanings.joined(separator: "；"))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("wordRow_\(entry.lemma)")
                    }
                }
            }
            .navigationTitle("生词本")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Text("共 \(model.count) 个生词")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("wordBookCount")
                }
            }
            .onAppear {
                Task { await model.load() }
            }
        }
    }
}
