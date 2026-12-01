# Tasks

## 5a Core 纯逻辑

- [x] 1.1 实现 `WordBookIntake`：从 `[MarkedWordToken]` + 选中句索引生成 `[WordEntry]`，只取 `isNewWord`，按 `lemma` 去重并跳过已在本中的 lemma；`phonetic` / `meanings` 取自 `DictionaryService`，缺失留空不编造。证据：CI Stage 2 覆盖去重、跳过已存在、非生词不入选、字段缺失留空共 4 类用例，全部 passed。
- [x] 1.2 实现 `ReviewQueueBuilder.dueEntries(_:now:)`：只纳入 `nextReviewAt <= now`，按 `nextReviewAt` → `addedAt` → `lemma` 三级排序，顺序确定。证据：CI Stage 2 覆盖空列表、未到期排除、同时间按加入时间、完全同时间按 lemma 兜底共 4 类用例。
- [x] 1.3 实现 `ReviewSession` 值类型状态机与 `ReviewRating`：`front → back → 下一条 / finished`，非法迁移被忽略，`summary` 累计三类评分。证据：CI Stage 2 覆盖初始为 front、`reveal` 后为 back、未翻面不可评分、三档评分计数、全部评完进入 finished 且 `current == nil`、summary 合计等于总数共 6 类用例。
- [x] 1.4 实现 `ShakeDetector` 状态机：合加速度模长阈值判定 + 去抖窗口，不引用 CoreMotion。证据：CI Stage 2 覆盖低幅不触发、超阈触发、去抖窗口内不重复、窗口外再触发共 4 类用例；`grep` 确认 Core 无 `import CoreMotion`。
- [x] 1.5 定义 `SpeechService` 协议（`speak` / `stop`）与测试用 `RecordingSpeechService`；本变更不把 AVFoundation 引入 Core。证据：CI Stage 2 断言 speak 记录文本与语言、stop 被调用；`grep` 确认 Core 无 `import AVFoundation`。
- [x] 1.6 完成 5a 静态自查：本机只运行 `npx --no-install openspec validate --all --strict`；确认新增 Core 文件无 UIKit / SwiftUI / CoreMotion / AVFoundation、模型 `Sendable`。证据：本机 validate 通过，CI Stage 1 / 2 全绿，报告列出文件与测试数。

## 5b iOS 生词本、复习会话、摇一摇与发音

- [x] 2.1 `WordBookTabView` 由空态占位改为真实列表：行显示词形 / 音标 / band 徽标 / 加入时间 / 复习状态，identifier 为 `wordRow_<lemma>` 等叶子节点；空态保留 `wordBookEmptyState`。证据：CI Stage 4 编译通过，T07 断言 3 行与徽标存在。
- [x] 2.2 结果页新增 `addToWordBookButton`：未选句时禁用，点击经 `WordBookIntake` 批量加入并显示 `addedCountNotice`；加入后生词本 Tab 可见新条目。证据：CI T04 / T05 / T06 仍 passed，`grep` 确认 View 不直接调用 repository。
- [x] 2.3 `ReviewSessionViewModel` 与复习 Tab：`startReviewButton`（无到期词禁用 + `reviewEmptyState`）、正面 `reviewCardFront`、`revealButton` 翻面、`reviewCardBack`、三档自评按钮、结束 `reviewSummary`；评分后按 `ReviewOutcome` 写回仓库。证据：CI Stage 4 通过，T08 断言翻面与自评推进；静态自查 View 不含调度计算。
- [x] 2.4 `MotionShakeObserver` 接入 `CMMotionManager` 并把采样喂给 `ShakeDetector`；加速度计不可用时隐藏摇动提示、显示 `randomReviewButton` 兜底，两条路径都进入同一个随机复习入口。证据：CI Stage 4 通过，模拟器下 T08 走按钮路径；`grep` 确认 `CMMotionManager` 只出现在 iOS 适配文件。
- [x] 2.5 `SpeechSynthesizerService` 接入 `AVSpeechSynthesizer`（`en-US`）；生词本行 `speakButton_<lemma>` 与复习卡片 `speakButton` 调用 `SpeechService`。证据：CI Stage 4 通过，UI 测试只点按钮不断言音频；`grep` 确认 View 不直接 import AVFoundation。
- [x] 2.6 `AppDependencies` 组合根注入 repository / scheduler / speech / shake 配置，并提供 T07 / T08 所需的 `--uitest-seed-wordbook` 预置（仅 UI 测试启动路径生效）。证据：CI Stage 4 通过；正常启动路径不预置数据，查看 `HomeView` 生词本 Tab 仍为空态。

## 5c UI 测试与整批验收

- [x] 3.1 新增 T07（生词本列表）：用 `--uitest-seed-wordbook` 预置 3 个词，断言三行列表与 band 徽标出现、点击 `speakButton_*` 不阻塞；附 `t07-wordbook` 截图与失败 UI 树。证据：CI Stage 5 显示 T01–T07 全部 passed，T07 有耗时记录。
- [x] 3.2 新增 T08（复习流程）：同一预置 → `startReviewButton` → `reviewCardFront` → `revealButton` → `reviewCardBack` → `rateFuzzyButton` → 断言推进（下一张正面或 `reviewSummary`）；不断言调度间隔数值，附 `t08-review-session` 截图。证据：CI Stage 5 显示 T08 passed 且有耗时记录。
- [x] 3.3 推送后完成整批验收：OpenSpec strict validate 0 failed，CI 六阶段全绿，artifact 正常；人工打开 T07 / T08 截图核对列表字段、徽标、翻面与统计；在真机（或实验室环境）手摇验证一次摇一摇触发与 TTS 发声。证据：CI run 46629597963 六阶段全绿（Stage 2 单测 119 例、Stage 5 UI 测试 8 例，T07 9.1s、T08 16.8s passed），artifact 正常，OpenSpec 15 passed / 0 failed；T07 截图核对通过（三行列表、band 徽标、复习状态徽标、加入时间均正常），T08 截图核对通过（正面 → 翻面 → 自评推进均正常）。**延期事项**：真机摇一摇触发与 TTS 发声因本机无 iOS 设备，延期到实验室演示前补验。
