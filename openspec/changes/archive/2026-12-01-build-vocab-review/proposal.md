# Proposal

## Why

C3 标出了生词、C4 讲清了句子，但词一旦离开页面就丢了——用户没有「攒起来、按间隔复习」的闭环，F3 至今只有空态占位与 C1 留下的模型与调度器。C5 把 F3 做成可用闭环：结果页一键入本 → 生词本列表可见 → 复习会话按间隔阶梯推进 → 摇一摇随时抽查 → 点喇叭听发音。

## What Changes

- 新增 `wordbook-ui` 能力：生词本 Tab 由空态占位改为真实列表（词形 / 音标 / band 徽标 / 加入时间 / 复习状态），支持按 lemma 去重的批量加入与单条删除，列表数据来自 `WordBookRepository`。
- 新增 `review-session` 能力：复习会话（正面看词回忆 → 翻面看释义 → 自评 认识 / 模糊 / 不认识 → 按 `ReviewScheduler` 推进 → 下一个），结束给出本次统计；调度推进复用 C1 的 `FixedIntervalReviewScheduler` 与 `WordEntry.reviewState` / `nextReviewAt`。
- 新增 `shake-to-review` 能力：首页摇一摇进入一次随机词复习（CoreMotion，技术点 c 的落点）；无加速度计（模拟器 / CI）时隐藏摇动提示并显示按钮兜底；传感器阈值判定做成 Core 纯状态机，单测只测状态机。
- 新增 `tts` 能力：生词本条目与复习卡片点喇叭发音（`AVSpeechSynthesizer`，英语语音）；不做录音评分、不做语音查词。
- 结果页新增「加入生词本」入口：作用于当前选中句内的生词（C4 已有选句交互），去重按 lemma。
- 测试：Core 新增纯逻辑（复习队列生成、调度推进、摇一摇状态机、语音协议）进单测；新增 T07（生词本列表）与 T08（复习流程：翻面 + 自评）；不断言任何 TTS 音频输出。

## Capabilities

### New Capabilities

- `wordbook-ui`: 生词本列表的展示契约、加入与去重规则、条目字段与空态。
- `review-session`: 复习队列生成、会话状态机（正 / 反 / 自评）、调度推进与本次统计。
- `shake-to-review`: 摇一摇触发判定、去抖与不可用时的降级入口。
- `tts`: 发音服务契约与调用点，明确不涉及音频断言与录音评分。

### Modified Capabilities

<!-- 无。wordbook / data-model 的模型与仓库契约保持不变；C5 只消费既有 WordEntry / ReviewScheduler / WordBookRepository。 -->

## Impact

- **Core**：后续新增复习队列与会话状态机、摇一摇判定状态机、`SpeechService` 协议；`Tests/WordPickCoreTests` 覆盖其纯逻辑，不依赖 CoreMotion / AVFoundation。
- **iOS**：`WordBookViewModel`（列表 / 加入 / 删除）、`ReviewSessionViewModel`（会话推进与统计）、`ShakeDetectorView` 适配 `CMMotionManager`、`SpeechSynthesizerService` 适配 `AVSpeechSynthesizer`；结果页加「加入生词本」按钮。
- **UI 测试**：新增 T07 / T08，用启动参数预置少量词；T01–T06 断言语义不变。
- **边界**：不做云端同步、不做通知推送、不做多词库切换、不做单词详情页、不做语音评分。
- **数据**：仍用 `InMemoryWordBookRepository`（C1），不做持久化迁移；应用重启后生词本清空属已知限制，持久化留待后续变更。
