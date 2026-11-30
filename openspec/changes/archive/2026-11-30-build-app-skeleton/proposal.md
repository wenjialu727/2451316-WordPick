# Proposal

## Why

拾词（WordPick）是面向备考雅思/四六级大学生的 iOS 应用，当前仓库仅含领域术语表与架构决策，尚无任何可运行代码或行为规范。为支撑后续 OCR、AI 讲解与复习闭环，需要先建立可编译、可单测、可 UI 测的应用骨架与核心领域模型，作为四周迭代的承载基础。

## What Changes

- 新增 `app-shell` 能力：SwiftUI 三 Tab 外壳，启动默认进入"拾词"Tab；拾词 Tab 提供"拍照识别"与"相册导入"两个入口占位；生词本 Tab 显示空态与当前生词计数；复习 Tab 提供占位入口。
- 新增 `data-model` 能力：定义 `WordEntry`、`Passage`、`WordBook` 领域模型与 `ReviewState`、`WordBand` 枚举，全部 `Codable` & `Equatable`，尽量 `Sendable`。
- 新增 `wordbook` 能力：定义 `WordBookRepository` 协议与本批 `InMemory` 实现；定义 `ReviewScheduler` 协议与 `FixedIntervalReviewScheduler`（间隔 1/3/7/14/30 天，复习失败重置为 1 天）。
- 确立三层结构：`WordPickCore`（本批实现）/ `WordPickVision`（本批仅 Stub 占位，TODO C2）/ `WordPickDatasetEvaluator`（本批仅打印占位并 `exit 0`）。
- App 采用生成式 Info.plist，预留相机与相册用途描述键；CI 建立六阶段流水线。

## Capabilities

### New Capabilities

- `app-shell`: iOS 应用的 SwiftUI 外壳——三 Tab 导航、启动默认 Tab、拾词入口占位、生词本空态与计数。
- `data-model`: 拾词领域模型——词条、文章、生词本及其枚举的结构与序列化契约。
- `wordbook`: 生词本仓库与间隔复习调度——词条的增改查与复习时间推进规则。

### Modified Capabilities

<!-- 本批无现有能力被修改。 -->

## Impact

新增 `Package.swift`、`Sources/WordPickCore/`、`WordPick.xcodeproj`、`iOS/`、`UITests/`、`.github/workflows/ci.yml`；不引入外部运行时依赖，不影响任何现有系统。本批为骨架与规范，不含 OCR、词表标注、AI 讲解与真实持久化。
