# Tasks

## 1. Swift Package 骨架

- [x] 1.1 创建 `Package.swift`（swift-tools-version 6.0，平台 iOS 17 / macOS 14），定义 WordPickCore、WordPickVision、WordPickDatasetEvaluator 三个 target 与 Tests/WordPickCoreTests；已核对 target 路径与目录一一对应
- [x] 1.2 在 `Sources/WordPickVision/Stub.swift` 写入占位实现并标注 `TODO(C2)`；目标依赖 WordPickCore，作为后续管线编译入口
- [x] 1.3 在 `Sources/WordPickDatasetEvaluator/main.swift` 写入打印占位并 `exit(0)` 的可执行入口；import WordPickCore / WordPickVision 验证包依赖链路

## 2. WordPickCore 领域模型

- [x] 2.1 实现 `WordEntry`、`Passage`、`WordBook`、`ReviewState`、`WordBand`（`Codable` & `Equatable`，全部 `Sendable`）；单测覆盖字段存取与 Codable 往返
- [x] 2.2 实现 `WordBook` 的统计（总数 + 按 `ReviewState` 分组计数）；单测覆盖统计与空本
- [x] 2.3 实现 `WordBookRepository` 协议与 `InMemoryWordBookRepository`（actor）；单测覆盖增、改、查、重复添加、未知更新与新实例不持久化

## 3. 复习调度

- [x] 3.1 实现 `ReviewScheduler` 协议与 `FixedIntervalReviewScheduler`（1/3/7/14/30 天，失败重置 1 天）；单测覆盖间隔推进、到顶保持 30 天与失败重置

## 4. Xcode 工程与 App 外壳

- [x] 4.1 手工生成 `WordPick.xcodeproj`（app target `WordPick`，Bundle ID `edu.tongji.wordpick`，`CFBundleDisplayName` 拾词；UITests target `WordPickUITests`），结构对齐作业 1 的 `CardReplica.xcodeproj`；Debug/Release 均配置相机 / 相册用途键与 `CFBundleDisplayName`，15 条源码引用已逐条核对存在
- [x] 4.2 配置 App target 编译同一份 `Sources/WordPickCore`（直接引用同一路径，不复制源码）；xcodebuild 验证由 CI 阶段 4 执行
- [x] 4.3 实现 SwiftUI `TabView` 三 Tab + 各 Tab 的 View 与 `@MainActor` ViewModel，通过 `AppDependencies` 注入仓库；拾词 Tab 两个入口占位、生词本 Tab 空态 + 计数、复习 Tab 占位
- [x] 4.4 编写 UI 测试 T01（三 Tab 齐全且默认拾词）、T02（生词本空态可见）、T03（拾词 Tab 两个入口按钮存在）与截图采集用例；模拟器执行结果由 CI 阶段 5 验证

## 5. CI 流水线

- [x] 5.1 新增 `.github/workflows/ci.yml` 六阶段（`swift build` → `swift test` → `swift run WordPickDatasetEvaluator` → `xcodebuild build` 模拟器 → 模拟器 UI 测试 → 截图 artifact + 失败摘要），工程名 `WordPick` 对齐作业 1
- [x] 5.2 推送后确认 CI 六阶段全绿 —— 已由 GitHub Actions run 46405718340 证实（swift build / swift test / evaluator / xcodebuild build / UI 测试 / 截图 artifact 全部通过）

## 6. 自查与收尾

- [x] 6.1 自查：`Package.swift` 目标与目录一致、`pbxproj` 引用路径逐条核对、无 C2–C6 功能代码、`npx --no-install openspec validate --all --strict` 通过
