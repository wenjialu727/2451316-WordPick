import SwiftUI

/// 生词本 Tab：空态提示 + 真实列表（词形 / 音标 / band / 加入时间 / 复习状态）+ 发音入口。
struct WordBookView: View {
    @ObservedObject var model: WordBookViewModel

    var body: some View {
        NavigationStack {
            Group {
                if model.isEmpty {
                    ContentUnavailableView {
                        Label("生词本为空", systemImage: "book")
                    } description: {
                        Text("在拾词页选中句子后点「加入生词本」，词条会出现在这里")
                    }
                    .accessibilityIdentifier("wordBookEmptyState")
                } else {
                    List(model.entries) { entry in
                        row(for: entry)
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

    private func row(for entry: WordEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.lemma)
                        .font(.headline)
                        .accessibilityIdentifier("wordRow_\(entry.lemma)")
                    Text(entry.band.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                        .accessibilityIdentifier("bandBadge_\(entry.lemma)")
                    Text(entry.reviewState.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("reviewStateBadge_\(entry.lemma)")
                }

                if !entry.phonetic.isEmpty {
                    Text(entry.phonetic)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !entry.meanings.isEmpty {
                    Text(entry.meanings.prefix(1).joined(separator: "；"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(entry.addedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            Button {
                model.speak(entry)
            } label: {
                Image(systemName: "speaker.wave.2")
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("speakButton_\(entry.lemma)")

            Button(role: .destructive) {
                Task { await model.delete(entry) }
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("deleteButton_\(entry.lemma)")
        }
        .padding(.vertical, 2)
    }
}
