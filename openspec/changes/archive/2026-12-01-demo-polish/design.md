# Design

## Context

C4 定义了 `ExplanationCache` 协议与内存实现，并把缓存接缝留在 `FallbackTutorService` / `TutorViewModel` 之外；C3 的 `OCR` 与 C5 的生词本 / 复习链路已稳定。C6 只补演示可靠性，不改任何既有对外契约。

约束：本机 Windows 无 Swift / Xcode 工具链，编译与测试全部交给 CI；语言数据不得编造；演示必须能在断网环境跑通。

## Goals / Non-Goals

**Goals**

- 断网时同一句讲解可直接命中缓存，不依赖网络。
- 数据集含真实拍摄页面，演示脚本可指定用页。
- 一条端到端 UI 测试锁住「拍 → 讲 → 存 → 复习」闭环。
- GitHub 首屏可用：README 有简介、功能、技术栈、徽章、截图。

**Non-Goals**

- 不加 F1–F3 之外的能力（不写作弊批改、不做语音查词）。
- 不做生词本持久化改造（仍 `InMemoryWordBookRepository`）。
- 不做性能优化、不做离线 OCR 增强。
- 不新增词表 / 词典 / 分级数据。

## Decisions

### 1. 磁盘缓存用单文件 JSON，原子替换写入

缓存落 `Caches/wordpick-explanations.json`，结构为 `{ "version": 1, "entries": { "<provider>|<fingerprint>": {...} } }`。写入走「临时文件 + `replaceItemAt`」原子替换，避免写一半被杀进程导致文件损坏。

理由：条目量级在演示场景是几十条，单文件足够；避免引入数据库依赖；原子替换让「损坏」只可能来自外部篡改，可被容错分支覆盖。

### 2. 只缓存 `source == .online` 的结果

离线降级结果不入缓存。理由：离线结果可由 `DictionaryService` 即时重算，缓存它会让「离线结果」被后续读到并标记成历史在线结果；同时保证缓存里每一行都对应一次真实在线调用，满足「不编造」约束。

### 3. 写入时机是「讲解成功后立即写」，而非「App 结束前写」

Shell 在后台被系统终止时不会执行退出钩子，「结束前写盘」会丢数据。讲解成功即写，代价是一次几十 KB 的文件写，演示场景可接受。

### 4. 损坏 / 缺失 / 版本不匹配一律降级为空缓存

读取失败不抛错、不阻塞讲解：`DiskExplanationCache` 内部把解码失败视为空映射并允许后续覆盖写。这样磁盘异常只会「少一次命中」，不会「讲不了」。

### 5. 缓存键沿用 C4 的 `ExplanationCacheKey`

`sentenceFingerprint`（FNV-1a，跨进程稳定）+ `provider`。不引入句子原文作为键，避免键体积与转义问题；调试时把句子原文一并写进条目便于人工核对（读取不使用）。

### 6. 预置缓存只来自真实在线结果，且必须可追溯

若在实验室用真实 key 抓到若干条在线讲解，可导出为预置缓存文件随包分发；每条必须记录 `capturedAt` 与 `provider`。若无 key 抓不到，则**不提供**预置缓存，演示走离线降级路径——不允许手写讲解内容冒充缓存。

### 7. 真实样本页只标注可核对的行

新增照片的 `ground-truth.json` 条目只包含人工逐行核对过的行；未能核对的部分不写或写 `unknown`。评测脚本对 `unknown` 行跳过，不影响既有 10 页的指标口径。

### 8. T09 走无 key 的离线路径

CI 无 DeepSeek key，T09 必须确定性通过：讲解断言 `explanationSource == 离线降级`；不断言难词数量、模型文本与缓存命中。缓存能力由单测覆盖，不在 UI 测试里断言。

### 9. 演示页指定写进文档而非代码

演示用页由 `docs/demo-script.md` 指定（`page-01.png` + `real-01.jpg`），代码不硬编码某张图。

## Risks / Trade-offs

- **预置缓存可能过期**：抓取日期与 provider 写在条目里，README 注明演示前需复核；过期不影响正确性，只影响观感。
- **真实照片 OCR 准确率低于合成页**：评测报告按页分组，避免拉低整体指标口径；演示脚本优先用合成页讲主流程。
- **T09 依赖完整链路，任一环节抖动都会失败**：只断言 identifier 先后出现，超时给足（识别 120s、后续每步 20s），失败附截图与 UI 树。

## Migration Plan

1. Core 新增 `DiskExplanationCache`（不改协议、不改内存实现）。
2. `AppDependencies` 切换缓存实现并注入。
3. 数据集追加照片与 ground truth 条目。
4. 界面文案与 README 收尾。
5. T09 就位后跑 CI，全绿即归档。

回滚：删掉 `DiskExplanationCache` 并把组合根换回 `InMemoryExplanationCache` 即可，其余变更互不依赖。
