import SwiftUI

/// 复习 Tab：未开始时显示到期数量与两个入口（开始 / 随机），进行中显示复习卡片。
struct ReviewView: View {
    @ObservedObject var model: ReviewViewModel
    @ObservedObject var shake: MotionShakeObserver

    var body: some View {
        NavigationStack {
            Group {
                if model.isActive {
                    sessionContent
                } else {
                    startContent
                }
            }
            .navigationTitle("复习")
            .task {
                await model.refresh()
                shake.onShake = {
                    Task { await model.startRandom() }
                }
                shake.start()
            }
        }
    }

    // MARK: - 入口

    private var startContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("待复习 \(model.dueCount) 个")
                .font(.headline)
                .accessibilityIdentifier("reviewDueCount")

            if model.dueCount == 0 {
                Text("当前没有到期需要复习的词，可以先随机复习")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("reviewEmptyState")
            }

            Button("开始复习") {
                Task { await model.start() }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.dueCount == 0)
            .accessibilityIdentifier("startReviewButton")

            Button("随机复习") {
                Task { await model.startRandom() }
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("randomReviewButton")

            if shake.isShakeHintVisible {
                Text("也可以摇一摇手机开始随机复习")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("shakeHint")
            }
        }
        .padding()
    }

    // MARK: - 会话

    @ViewBuilder
    private var sessionContent: some View {
        switch model.phase {
        case .front:
            frontCard
        case .back:
            backCard
        case .finished:
            summaryContent
        }
    }

    private var frontCard: some View {
        VStack(spacing: 16) {
            Text(model.current?.lemma ?? "")
                .font(.largeTitle)
                .bold()
                .accessibilityIdentifier("reviewCardFront")

            Button {
                model.speakCurrent()
            } label: {
                Label("发音", systemImage: "speaker.wave.2")
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("speakButton")

            Button("显示释义") {
                model.reveal()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("revealButton")
        }
        .padding()
    }

    private var backCard: some View {
        VStack(spacing: 16) {
            Text(model.current?.lemma ?? "")
                .font(.title)
                .bold()
                .accessibilityIdentifier("reviewCardBack")

            if let phonetic = model.current?.phonetic, !phonetic.isEmpty {
                Text(phonetic)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let meanings = model.current?.meanings, !meanings.isEmpty {
                Text(meanings.joined(separator: "；"))
                    .font(.body)
                    .multilineTextAlignment(.center)
            } else {
                Text("暂无可查证释义")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button("不认识") {
                    Task { await model.rate(.unknown) }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("rateUnknownButton")

                Button("模糊") {
                    Task { await model.rate(.fuzzy) }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("rateFuzzyButton")

                Button("认识") {
                    Task { await model.rate(.known) }
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("rateKnownButton")
            }
        }
        .padding()
    }

    @ViewBuilder
    private var summaryContent: some View {
        if let summary = model.summary {
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle")
                    .font(.largeTitle)
                    .foregroundStyle(.green)

                Text("本次复习完成")
                    .font(.headline)
                    .accessibilityIdentifier("reviewSummary")

                Text("共 \(summary.total) 个 · 认识 \(summary.known) · 模糊 \(summary.fuzzy) · 不认识 \(summary.unknown)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("reviewSummaryDetail")

                Button("返回") {
                    Task { await model.finish() }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("reviewFinishButton")
            }
            .padding()
        }
    }
}
