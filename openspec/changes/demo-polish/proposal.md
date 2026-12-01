# Proposal

## Why

F1–F3 已经跑通：拍照取词、AI 讲句、生词本复习闭环在 CI 上稳定通过。但「答辩现场能不能稳定演示」还没被验证过：讲解只缓存在内存里，一断网就回到离线降级；数据集只有 10 页合成页，缺真实拍摄样本；没有任何一条测试覆盖「从拍到复习」的完整链路；README 也还没有（GitHub 上首屏无介绍、无徽章、无截图）。

C6 不新增功能，只做演示可靠性：把讲解缓存落盘形成断网预案、补齐真实样本页、用一条端到端 UI 测试锁住完整闭环、收尾界面文案与仓库门面。

## What Changes

- 新增 `demo-cache` 能力：实现 C4 预留的 `ExplanationCache` 磁盘实现——在线讲解成功后立即原子写盘，断网时同一句直接命中缓存；损坏或缺失文件视为空缓存，不影响讲解可用性。预置缓存只允许来自真实在线结果，可追溯到抓取日期，不编造。
- 新增 `demo-dataset` 能力：把 1–2 张真实公开素材（无版权风险的外刊 / 教材页面照片）收编进 `Dataset/images`，ground truth 只标注人工可核对的行，其余显式标 `unknown`；演示脚本指定演示用页。
- 新增 `demo-walkthrough` 能力：新增 T09 端到端 UI 测试——种子图 → 识别 → 点词选句 → 讲解（离线路径）→ 加入生词本 → 生词本 Tab 看到新词 → 复习 Tab 完成一轮；只断言关键 identifier 的先后出现，不断言模型文本。
- 新增 `polish` 能力：结果页滚动与按钮可达性、按钮与空态文案统一、复习结束统计展示、英文 README（简介 / 三功能 / 技术栈 / CI 徽章 / 截图 / 运行说明 / 提交物清单）。
- 测试：磁盘缓存单测（写读回环、跨实例可见、损坏文件容错、只缓存在线结果）；T09 覆盖闭环；不新增任何 Core 语言数据。

## Capabilities

### New Capabilities

- `demo-cache`: 讲解缓存落盘契约、写入时机、命中语义、损坏容错与预置数据来源约束。
- `demo-dataset`: 演示样本页的收编规则、标注边界与演示页指定方式。
- `demo-walkthrough`: 端到端演示链路的自动化验证范围与断言边界。
- `polish`: 演示相关的界面细节与仓库门面（README）要求。

### Modified Capabilities

<!-- 无。tutoring / ai-provider / offline-fallback / wordbook-ui / review-session 的对外契约不变；C6 只提供新的缓存实现与界面细节。 -->

## Impact

- **Core**：新增 `DiskExplanationCache`（实现既有 `ExplanationCache` 协议）；`InMemoryExplanationCache` 保留用于单测与无磁盘环境。
- **iOS**：`AppDependencies` 把缓存实现换成磁盘版并注入 `FallbackTutorService` 与 `TutorViewModel`；结果页滚动与文案微调；复习结束统计展示微调。
- **数据集**：`Dataset/images` 新增真实照片，`Dataset/ground-truth.json` 追加对应条目（可核对行标真值，其余 `unknown`）。
- **UI 测试**：新增 T09；T01–T08 断言语义不变。
- **文档**：新增英文 `README.md`（含 CI 徽章与演示截图）。
- **边界**：不做新功能、不做持久化改造（生词本仍为内存仓库）、不做性能优化、不新增语言数据。
