# AGENTS.md

拾词（WordPick）项目的代理（agent）执行手册。开始任何批次前先读本文件、`PROJECT_RULES.md`、`CONTEXT.md` 与 `docs/adr/` 全部 ADR。

## 1. 项目定位

- **产品**：拾词 WordPick —— 拍摄或从相册导入英语文章页，OCR 识别后以词为单位标出生词，提供 AI 讲解，并收入生词本按间隔复习。
- **用户**：备考雅思 / 四六级的大学生（本人即真实用户）。
- **MVP 三功能**：F1 拍文取词、F2 AI 讲句答疑（DeepSeek 为主 + 离线词典兜底）、F3 生词本复习闭环。写作批改移出基线，语音查词为加分项。
- **技术要求（7 项满足 4 项，留冗余）**：b AI、c 传感器（相机）、d 网络多线程、e 图像音视频；a AR / f WWDC 2026 新特性 / g VisionOS 不进基线。

## 2. 三层结构

仓库采用三层分离，便于单测与 CI 验证：

| 层 | 形态 | 职责 | 本批状态 |
|---|---|---|---|
| **WordPickCore** | Swift Package（`Sources/WordPickCore`） | 领域模型（WordEntry / Passage / WordBook）、Repository 协议、ReviewScheduler；平台无关、可单测 | 批次 1 提案，批次 2 实现 |
| **WordPickVision** | Swift Package（`Sources/WordPickVision`） | 矩形检测、透视矫正、词级 OCR，复用作业 CardReplica 的 CardVision 管线思路；输出词框用于回贴高亮 | 批次 1-2 仅 Stub 占位（TODO C2） |
| **iOS App + UITests + Evaluator** | Xcode 工程 | SwiftUI 外壳（TabView 三 Tab）+ MVVM ViewModel；UI 测试；`WordPickDatasetEvaluator` 命令行评估 OCR | 批次 2 起实现 |

App target 与 `Package.swift` **共用同一份 `Sources/WordPickCore`**，不复制两份。

## 3. Windows 环境约束

- 本机 **无 Swift / Xcode 工具链**：禁止在本机运行 `swift build` / `swift test` / `xcodebuild`。编译、单测、UI 测试全部交给 GitHub Actions（macOS runner）。
- 本机可运行：`npm`、`npx`、`openspec` CLI、`git`。
- 不要为了"本地验证"去安装 Swift 工具链；也不要写需要本机 Swift 才能跑的脚本。

## 4. 命令手册

```powershell
# OpenSpec 初始化（仅首次）
npm install
npm run spec:init           # = openspec init --tools trae --profile core

# 规范校验（每批必过）
npx --no-install openspec validate --all --strict

# 查看某条变更的待办
npx --no-install openspec list-todos build-app-skeleton

# Git（精确 add，禁止 git add -A）
git add <本批具体文件>
git commit -m "<type>: <conventional message>"
```

注意：PowerShell 用 `;` 分隔命令，不支持 `&&` / `||`；不要用 `cmd /c`。

## 5. 常见坑

- **`scripts/trae/` 不得提交进仓库**：它是代理的临时草稿，已被 `.gitignore` 排除；`git add` 时只 add 本批交付文件，绝不 `git add -A`。
- **语言数据不编造**：词义、例句、词频分级要么来自可信词典/固定数据集，要么显式标 `unknown`。
- **OCR 是概率性功能**：不写"断言识别结果 = 某字符串"的单测；用固定数据集 + Ground Truth 跑 `WordPickDatasetEvaluator` 评估。
- **ViewModel 规则**：`@MainActor` + `ObservableObject`；业务逻辑不进 View。
- **一次一批**：每批完成后停下，输出完成报告（改动文件清单 / 关键决策 / 与计划偏差 / 自查结果），commit 后等用户回复"继续"再进下一批。
- **每批一个英文 conventional commit**，精确 `git add` 本批文件。
- **默认分支是 `main`**：推送时用 `git push -u origin main`。
