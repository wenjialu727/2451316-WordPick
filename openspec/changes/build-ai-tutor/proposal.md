# Proposal

## Why

C3 已让结果页能按 band 标出 138 个词里的 11 个生词，但用户看到生词之后仍缺最关键的一步：**这句话到底怎么读**。备考雅思 / 四六级的真实场景是「读到长难句卡住 → 想知道语法结构、语义脉络、句中难词」，而不是逐个查词。C4 落地 F2「AI 讲句答疑」：点选句 → 拿到结构化讲解，并在断网或未配置 key 时用 C3 的离线词典兜底，保证答辩现场不翻车。

## What Changes

- 新增 `tutoring` 能力：定义与供应商无关的 `TutorService` 协议与结构化 `Explanation` 模型（语法要点、语义解读、难词列表、来源标记、会话标识），Core 可单测；配套确定性句子组装，把 `[WordToken]` 聚成可选中的句子。
- 新增 `ai-provider` 能力：接入 DeepSeek 的 OpenAI 兼容 chat completions（`POST https://api.deepseek.com/v1/chat/completions`，`deepseek-chat`），走 `URLSession` async/await（技术点 d 的落点）；传输层可注入，单测用 `URLProtocol` mock，**禁止真实网络**；API key 由配置注入，代码库不落真实 key。
- 新增 `offline-fallback` 能力：网络失败、超时、未配置 key、响应无法解析时降级为离线讲解——用 `DictionaryService` 查句内词拼出结构化结果并标记「离线降级」，不编造释义。
- 追问上下文：`Explanation` 携带 `conversationId`，追问请求携带历史消息列表；C4 只在内存中保留当前会话，不做会话持久化。
- 预留讲解结果缓存接口（供 C6 演示闭环复用），C4 仅定义协议与内存实现，不落盘。
- iOS 接入：结果页点句选中 → 「讲解这句」→ 讲解卡片（结构 / 语义 / 难词 / 来源标签），MVVM 走 `@MainActor` ViewModel；新增 T06，用离线兜底路径断言讲解卡片出现，不断言真实 AI 内容。

## Capabilities

### New Capabilities

- `tutoring`: 供应商无关的讲解契约、结构化讲解模型、追问上下文、缓存接口，以及把 OCR 词元组装成可选句子的确定性规则。
- `ai-provider`: DeepSeek chat completions 的请求 / 响应映射、可注入传输层、密钥注入与不落库约束、超时与错误分类。
- `offline-fallback`: 降级触发条件、基于离线词典的结构化讲解拼装、来源标记与「不得编造语言数据」的硬约束。

### Modified Capabilities

<!-- 无。app-shell、capture、word-ocr、vocab-marking、lemmatization、offline-dictionary、data-model 的需求契约保持不变；C4 只消费其既有输出。 -->

## Impact

- **Core**：后续新增 `TutorService` 协议、`Explanation` / `GrammarPoint` / `DifficultWord` 模型、句子组装、离线讲解拼装与缓存协议；`Tests/WordPickCoreTests` 用测试替身与 `URLProtocol` mock 覆盖，不触网。
- **iOS**：后续新增 `DeepSeekTutorService`（`URLSession`）、`TutorViewModel`（`@MainActor`）、讲解卡片视图与句选中交互；`AppDependencies` 组合「有 key 走在线 + 失败降级离线」，无 key 直接离线。
- **配置与安全**：API key 只从 `UserDefaults` / 环境变量 / 启动参数读取，仓库、测试与 CI 一律不含真实 key；日志不打印 key 与完整请求体。
- **UI 测试**：新增 T06；T01–T05 断言语义不变。CI 无 key，T06 走离线兜底路径，因此不依赖网络稳定性与模型输出内容。
- **边界**：本变更不做会话持久化、不做讲解结果落盘、不做生词入本与复习（F3 留 C5），不改 C3 的标注与色板。
