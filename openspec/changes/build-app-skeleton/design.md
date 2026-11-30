# Design

## Context

参见 `proposal.md` — Why。当前仓库仅有 `CONTEXT.md` 与 `docs/adr/`，无源码。开发机为 Windows，无 Swift/Xcode 工具链，所有编译与测试在 GitHub Actions（macOS runner）执行；本机仅运行 npm / openspec / git。

## Goals / Non-Goals

**Goals:**

- 建立可编译、可单测、可 UI 测的三层骨架。
- 固化领域模型与生词本 / 复习调度的行为契约。
- App target 与 `Package.swift` 共用同一份 `Sources/WordPickCore`，杜绝双份源码。

**Non-Goals:**

- OCR 词级识别、词框回贴（后续批次，C2）。
- 词表分级标注、AI 讲解服务、离线词典。
- 真实持久化（本批仅内存实现）。
- Vision 管线与 Evaluator 的真实逻辑（本批仅占位）。

## Decisions

1. **三层结构（WordPickCore / WordPickVision / iOS App + UITests + Evaluator）**
   - 选择理由：领域逻辑进入可单测的 SwiftPM target，UI 依赖注入仓库，概率性 OCR 与评估隔离，便于 CI 脱离模拟器验证核心逻辑。
   - 备选：单 target 全堆在 app 里——会导致核心逻辑无法在 CI 上脱离模拟器单测，排除。
   - 本批状态：`WordPickVision` 仅 `Stub.swift`（标注 `// TODO(C2)`），`WordPickDatasetEvaluator` 仅 `main.swift` 打印占位并 `exit 0`，均为后续批次预留编译入口。

2. **MVVM + `@MainActor` + `ObservableObject`**
   - 每个 Tab 一个 SwiftUI `View` + 一个标注 `@MainActor` 的 `ObservableObject` ViewModel；业务逻辑不进 View（见 `PROJECT_RULES.md`）。
   - 通过 `AppDependencies` 注入 `WordBookRepository`，便于测试时替换为 mock / 内存实现。

3. **生成式 Info.plist 预留相机 / 相册用途键**
   - `GENERATE_INFOPLIST_FILE = YES`；在 Debug 与 Release 两个配置均设置 `INFOPLIST_KEY_NSCameraUsageDescription`（"用于拍摄英语文章并识别生词"）、`INFOPLIST_KEY_NSPhotoLibraryUsageDescription`（"用于从相册导入英语文章并识别生词"）、`INFOPLIST_KEY_CFBundleDisplayName = "拾词"`。
   - 本批不真正调用相机 / 相册，但用途键必须存在，避免后续接入时因 Info.plist 缺键被系统拒绝。

4. **CI 六阶段**
   - 顺序：`swift build` → `swift test` → `swift run WordPickDatasetEvaluator` → `xcodebuild build`（模拟器）→ 模拟器 UI 测试 → UI 截图 artifact + 失败摘要。工程名 `WordPick`，对齐作业 1 的 CardReplica 流水线。

## Risks / Trade-offs

- **Windows 无法本地编译** → 全部依赖 CI；`pbxproj` 与 `Package.swift` 必须在提交前人工逐条核对路径，避免 CI 才发现引用错误。
- **pbxproj 手工生成易错** → 参考作业 1 的 `CardReplica.xcodeproj` 结构，逐条核对文件引用与 build phase。
- **InMemory 仓库不持久化** → 演示时重启数据丢失；本批可接受，真实持久化留到后续批次。
- **Vision / Evaluator 仅占位** → 本批 CI 的 evaluator 阶段只验证可执行入口存在，不评估 OCR 指标；真实评估在 C2 及之后引入。
