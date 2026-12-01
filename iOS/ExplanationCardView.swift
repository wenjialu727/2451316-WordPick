import SwiftUI

/// 结果页的讲句区：已选句 → 「讲解这句」→ 讲解卡片。
/// 仅在选中句子后才出现按钮，避免无输入时误触。
struct TutorSectionView: View {
    @ObservedObject var tutor: TutorViewModel
    let sentence: String?

    var body: some View {
        VStack(spacing: 8) {
            if let sentence = sentence {
                Text(sentence)
                    .font(.callout)
                    .italic()
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("selectedSentence")

                Button {
                    Task { await tutor.explain(sentence: sentence) }
                } label: {
                    Label("讲解这句", systemImage: "text.bubble")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(tutor.isLoading)
                .accessibilityIdentifier("explainButton")
            }

            switch tutor.state {
            case .idle:
                EmptyView()
            case .loading:
                ProgressView()
                    .accessibilityIdentifier("explanationLoading")
            case .ready(let explanation):
                ExplanationCardView(explanation: explanation)
            case .failed(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("explanationError")
            }
        }
    }
}

/// 讲解卡片：语法 / 语义 / 难词三分区 + 来源标签。
/// 所有 identifier 都挂在叶子节点上，容器不加 identifier（C2 教训：父级 identifier 会传播覆盖子元素）。
struct ExplanationCardView: View {
    let explanation: Explanation

    private var sourceLabel: String {
        explanation.source == .online ? "AI 讲解" : "离线降级"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("讲解")
                    .font(.headline)
                    .accessibilityIdentifier("explanationCard")
                Spacer()
                Text(sourceLabel)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                    .accessibilityIdentifier("explanationSource")
            }

            section(title: "语法结构", identifier: "explanationGrammar") {
                if explanation.grammarPoints.isEmpty {
                    Text("离线模式无语法结构分析")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(explanation.grammarPoints.enumerated()), id: \.offset) { _, point in
                        Text("· \(point.title)：\(point.detail)")
                            .font(.footnote)
                    }
                }
            }

            section(title: "语义解读", identifier: "explanationSemantic") {
                Text(explanation.semanticReading)
                    .font(.footnote)
            }

            section(title: "难词", identifier: "explanationDifficultWords") {
                if explanation.difficultWords.isEmpty {
                    Text("暂无可查证词条")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(explanation.difficultWords.enumerated()), id: \.offset) { _, word in
                        Text("\(word.word)  \(word.phonetic)  \(word.meaning)")
                            .font(.footnote)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.secondary.opacity(0.08))
        )
    }

    @ViewBuilder
    private func section<Content: View>(
        title: String,
        identifier: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .bold()
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}
