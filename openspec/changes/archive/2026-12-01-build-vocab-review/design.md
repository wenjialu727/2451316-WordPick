# Design

## Context

参见 `proposal.md` — Why。C1 已给出 `WordEntry`（`lemma` / `surfaceForm` / `band` / `phonetic` / `meanings` / `addedAt` / `reviewState` / `nextReviewAt`）、`WordBookRepository`（`allEntries` / `entry(id:)` / `add` / `update`）、`FixedIntervalReviewScheduler`（`nextReview(after:completedStep:succeeded:) -> ReviewOutcome`）与 `ReviewState`（`new` / `learning` / `mastered`）。C5 不再造模型，只补「列表 + 会话 + 触发 + 发音」四层，并把能测的纯逻辑全部下沉 Core。

## Goals / Non-Goals

**Goals:**

- 复习队列与推进规则完全确定、可在 CI 单测（无 UI、无传感器、无音频）。
- 结果页 → 生词本 → 复习 → 统计 一条真实链路走通，不留占位。
- 摇一摇与 TTS 都是薄适配层，传感器与音频库不外泄进 Core。
- UI 测试可在模拟器上稳定跑：不依赖加速度计、不依赖声音输出。

**Non-Goals:**

- 不做持久化（仍是 `InMemoryWordBookRepository`）、不做云端同步、不做通知提醒。
- 不做单词详情页、不做例句、不做语音评分与语音查词。
- 不做多词库切换与自定义复习间隔。

## Decisions

### 1. 加入生词本的作用域是「当前选中句内的生词」

结果页已有「点词框 → 选中所在句」（C4）。「加入生词本」按钮作用于该句：

1. 从选中句的 token 索引取 `MarkedWordToken`；
2. 只取 `isNewWord == true`；
3. 按 `lemma` 去重（同时对已在本中的词跳过，`repository.allEntries()` 里的 lemma 集合）；
4. 构造 `WordEntry`：`lemma` / `surfaceForm` / `band` 取自标注，`phonetic` 与 `meanings` 来自 `DictionaryService`（无条目则留空，不编造），`source` 记为 `"ocr"`，`addedAt = now`，`reviewState = .new`，`nextReviewAt = now`。

**理由**：复习的最小自然单位是「一组刚遇到的词」，逐词加入需要词详情页（本变更非目标），而句级批量加入在 UI 上只需一次点击。按钮在未选句时禁用，避免空操作。

**备选**：点词即加入（长按加词）——需要第二套手势与更细的 UI 反馈，收益不足，排除。

### 2. 复习队列与会话状态机下沉 Core

```swift
public struct ReviewQueueBuilder: Sendable {          // 纯函数
    public func dueEntries(_ entries: [WordEntry], now: Date) -> [WordEntry]
}

public struct ReviewSession: Sendable {               // 值类型状态机
    public enum Phase: Equatable, Sendable { case front, back, finished }
    public struct Summary: Equatable, Sendable {
        public let total: Int
        public let known: Int
        public let fuzzy: Int
        public let unknown: Int
    }
    public init(entries: [WordEntry])
    public var current: WordEntry? { get }
    public var phase: Phase { get }
    public mutating func reveal()               // front → back
    public mutating func rate(_ rating: ReviewRating)  // back → 下一条 / finished
    public var summary: Summary { get }
}

public enum ReviewRating: String, Equatable, Sendable {
    case known      // 认识
    case fuzzy      // 模糊
    case unknown    // 不认识
}
```

**队列顺序**：先按 `nextReviewAt` 升序（到期的先复习），同时间按 `addedAt` 升序，最后按 `lemma` 字典序兜底，保证顺序确定。只纳入 `nextReviewAt <= now` 的条目；`mastered` 且未到期的词不进入队列。

**评分映射**（复用 C1 调度器语义）：`known → succeeded = true`、`fuzzy / unknown → succeeded = false`；`completedStep` 取 `ReviewOutcome.completedStep` 的既有约定（学习阶梯步数）。会话只计算 `ReviewOutcome` 并交给上层写回仓库，自己不改仓库。

**理由**：状态机是值类型，`phase` 的合法迁移（`reveal` 只能在 `front`、`rate` 只能在 `back`）在 Core 单测里全覆盖；UI 只渲染 `phase` 与按钮。

### 3. 摇一摇判定是 Core 纯状态机，传感器只做采样

```swift
public struct ShakeDetector: Sendable {
    public struct Configuration: Sendable {
        public let threshold: Double      // 合加速度模长阈值，默认 2.0g
        public let debounce: TimeInterval // 默认 1.0s
    }
    public mutating func consume(acceleration: (x: Double, y: Double, z: Double), at time: TimeInterval) -> Bool
}
```

判定：`sqrt(x²+y²+z²) >= threshold` 且距上次触发 ≥ `debounce` → 触发一次。iOS 侧 `MotionShakeObserver` 订阅 `CMMotionManager.startAccelerometerUpdates`，把采样喂给该状态机。

**降级**：`CMMotionManager.isAccelerometerAvailable == false`（模拟器 / CI）时不显示摇动提示，改为显示 `randomReviewButton`，点击等价进入一次随机词复习。两条路径都调用同一个 `ReviewSessionViewModel.startRandom()`，因此 CI 的 T08 走按钮路径即可。

**理由**：状态机与传感器解耦后，单测只需喂样本序列（低幅不触发、超阈触发、去抖窗口内不重复触发），不需要 CoreMotion。

### 4. TTS 只做协议 + 适配，不测音频

```swift
public protocol SpeechService: Sendable {
    func speak(_ text: String, language: String)
    func stop()
}
```

iOS 实现 `SpeechSynthesizerService` 用 `AVSpeechSynthesizer` + `AVSpeechUtterance`，`language = "en-US"`，`rate` 取默认值。调用点：生词本行右侧喇叭按钮（`speakButton_<lemma>`）与复习卡片正面的喇叭按钮（`speakButton`）。

**理由**：`AVSpeechSynthesizer` 在 CI 模拟器上无音频输出可断言，把协议抽出来后单测用 `RecordingSpeechService` 验证「点喇叭调用了 speak 且文本正确」，音频质量留给人工演示验收。

### 5. 数据流与 ViewModel 边界

- `WordBookViewModel`（`@MainActor`）：持有 repository，发布 `entries: [WordEntry]`（按 `addedAt` 降序）、`isLoaded`；提供 `refresh()` / `add(entries:)` / `delete(_:)`。所有去重逻辑在 Core 的 `WordBookIntake`（纯函数）里，VM 只负责调用与刷新。
- `ReviewSessionViewModel`（`@MainActor`）：持有 `ReviewSession`、scheduler 与 repository；`startRandom()` 取一条随机到期词（无到期词时回退全量随机）、`start()` 取全部到期词；`reveal()` / `rate(_:)` 推进；`rate` 后把新的 `ReviewOutcome` 写回仓库（`update`）。
- View 层不构造仓库、不做调度计算；`AppDependencies` 注入 repository / scheduler / speech / shake 配置。

### 6. UI 与 UI 测试

- 生词本 Tab：空态保留（`wordBookEmptyState`）；有数据时 `List`，每行 identifier `wordRow_<lemma>`，行内包含 `bandBadge_<lemma>`、`reviewStateBadge_<lemma>`、`speakButton_<lemma>`。
- 结果页：`addToWordBookButton`（未选句时 `.disabled`），点击后显示 `addedCountNotice`（「已加入 N 个生词」）。
- 复习 Tab：`startReviewButton`（到期词为 0 时禁用并显示 `reviewEmptyState`）；会话页正面 `reviewCardFront` + 释义隐藏，点击或 `revealButton` 翻面后出现 `reviewCardBack` 与三个自评按钮 `rateKnownButton` / `rateFuzzyButton` / `rateUnknownButton`；结束时 `reviewSummary`。
- **T07**：启动参数 `--uitest-seed-wordbook` 预置 3 个词（不入真实数据），断言 `wordRow_*` 出现 3 行、`bandBadge_*` 存在；点 `speakButton_*` 不断言音频。
- **T08**：同一预置 → 复习 Tab → `startReviewButton` → `reviewCardFront` → `revealButton` → `reviewCardBack` 出现 → 点 `rateFuzzyButton` → 断言卡片推进（正面重新出现或 `reviewSummary` 出现）。
- 所有 identifier 挂在叶子节点；不给含子 identifier 的容器加 identifier（C2 教训）。

## Risks / Trade-offs

- **重启丢数据**：`InMemoryWordBookRepository` 无持久化，属 C1 既定边界；答辩前需说明，或演示中不重启应用。
- **复习间隔太短导致「无到期词」**：`FixedIntervalReviewScheduler` 首步间隔按既有实现，演示时用 `startRandom()`（不限到期）兜底。
- **摇一摇在真机误触发**：阈值 2.0g + 1s 去抖；误触发只会多一次复习，无破坏性。
- **TTS 语音资源缺失 / 无声音**：`AVSpeechSynthesizer` 在无声设备上仍走完回调，UI 不阻塞；不做失败提示，避免噪音。
- **句子级批量加入可能加多了词**：淡化为选择：只有 `isNewWord` 的词才入本，且可在生词本删除单条。
- **T07 / T08 依赖预置数据**：预置走启动参数，仅在 UI 测试启动路径生效，不影响正常使用。

## Migration Plan

1. 先落 Core：`WordBookIntake`、`ReviewQueueBuilder`、`ReviewSession`、`ShakeDetector`、`SpeechService` + 单测（不依赖 iOS 框架）。
2. 再接 iOS：两个 ViewModel、三个 View、`AppDependencies` 组合、结果页加入按钮。
3. 最后补 T07 / T08 与整批验收。
4. 无数据迁移；回滚时移除入口即可，C1–C4 行为不变。
