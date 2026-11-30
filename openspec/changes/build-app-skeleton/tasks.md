# Tasks

## 1. Swift Package 骨架

- [ ] 1.1 创建 `Package.swift`（swift-tools-version 6.0，平台 iOS 17 / macOS 14），定义 WordPickCore、WordPickVision、WordPickDatasetEvaluator 三个 target 与 Tests/WordPickCoreTests；验证 `swift build`（CI）目标与目录一致
- [ ] 1.2 在 `Sources/WordPickVision/Stub.swift` 写入占位实现并标注 `// TODO(C2)`；验证该 target 可编译
- [ ] 1.3 在 `Sources/WordPickDatasetEvaluator/main.swift` 写入打印占位并 `exit 0` 的可执行入口；验证 `swift run WordPickDatasetEvaluator` 退出码为 0

## 2. WordPickCore 领域模型

- [ ] 2.1 实现 `WordEntry`、`Passage`、`WordBook`、`ReviewState`、`WordBand`（`Codable` & `Equatable`，尽量 `Sendable`）；验证单测覆盖 Codable 往返与字段存取
- [ ] 2.2 实现 `WordBook` 的统计（总数 + 按 `ReviewState` 分组计数）；验证单测覆盖统计正确性
- [ ] 2.3 实现 `WordBookRepository` 协议与 `InMemoryWordBookRepository`；验证单测覆盖增、改、查与重启不持久化

## 3. 复习调度

- [ ] 3.1 实现 `ReviewScheduler` 协议与 `FixedIntervalReviewScheduler`（1/3/7/14/30 天，失败重置 1 天）；验证单测覆盖间隔推进与失败重置

## 4. Xcode 工程与 App 外壳

- [ ] 4.1 手工生成 `WordPick.xcodeproj`（app target `WordPick`，Bundle ID `edu.tongji.wordpick`，`CFBundleDisplayName` 拾词；UITests target `WordPickUITests`），参考作业 1 的 `CardReplica.xcodeproj`；验证 Debug/Release 均配置相机 / 相册用途键与 `CFBundleDisplayName`
- [ ] 4.2 配置 App target 编译同一份 `Sources/WordPickCore`（不复制源码）；验证 `xcodebuild build`（模拟器）通过
- [ ] 4.3 实现 SwiftUI `TabView` 三 Tab + 各 Tab 的 View 与 `@MainActor` ViewModel，通过 `AppDependencies` 注入仓库；拾词 Tab 两个入口占位、生词本 Tab 空态 + 计数、复习 Tab 占位；验证 UI 测试 T01/T02/T03 通过
- [ ] 4.4 编写 UI 测试 T01（三 Tab 齐全）、T02（生词本空态可见）、T03（拾词 Tab 两个入口按钮存在）；验证在模拟器上全部通过

## 5. CI 流水线

- [ ] 5.1 新增 `.github/workflows/ci.yml` 六阶段（`swift build` → `swift test` → `swift run WordPickDatasetEvaluator` → `xcodebuild build` 模拟器 → 模拟器 UI 测试 → 截图 artifact + 失败摘要），工程名 `WordPick` 对齐作业 1；验证推送后 CI 六阶段全绿

## 6. 自查与收尾

- [ ] 6.1 自查：`Package.swift` 目标与目录一致、`pbxproj` 引用路径逐条核对、无 C2–C6 功能代码、`npx --no-install openspec validate --all --strict` 通过；验证输出自查清单无遗留项
