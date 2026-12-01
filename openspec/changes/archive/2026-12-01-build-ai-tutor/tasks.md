# Tasks

## 4a Core 讲解契约、句子组装与离线兜底

- [x] 1.1 在 `Sources/WordPickCore` 定义 `TutorService` 协议与 `TutorRequest`、`TutorMessage`、`Explanation`、`GrammarPoint`、`DifficultWord`、`ExplanationSource`、`TutorError`；所有模型 `Sendable` + `Equatable`，协议 `Sendable`，不引用 URLSession / SwiftUI / Vision。证据：CI Stage 2 编译通过，`grep` 确认 Core 该文件无 `URLSession` / `import UIKit` / `import SwiftUI`。
- [x] 1.2 实现确定性 `SentenceSegmenter`：按词框垂直距离聚行、行内按 `minX` 排序拼接、按 `. ! ?` 切句并保留句末标点，输出 `[Sentence]`（`text` + token 索引区间）。证据：CI Stage 2 单测覆盖单行多词、跨行、多句切分、索引区间与原 token 对齐、空输入共 5 类用例全部 passed，且不依赖 Vision 运行时。
- [x] 1.3 实现 `OfflineTutorService`：按空白切句内词 → `Lemmatizer` 还原 → `DictionaryService` 查询 → 命中词生成 `DifficultWord`（中文释义首条 / 音标 / 词性），未命中与空字段一律跳过，`grammarPoints` 返回空数组，`source = .offlineFallback`。证据：CI Stage 2 用 C3 已审查 fixture 覆盖命中、未命中、字段缺失、整句无命中、来源标记，测试预期逐条对应 ECDICT 来源行。
- [x] 1.4 定义 `ExplanationCache` 协议与 `ExplanationCacheKey`，提供 `InMemoryExplanationCache`；本变更不接持久化。证据：CI Stage 2 覆盖命中、未命中、重复存储覆盖旧值；`AppDependencies` 默认注入内存实现，代码库无磁盘缓存的读写路径。
- [x] 1.5 定义 `TutorConfiguration`：按「启动参数 `--tutor-api-key` → 环境变量 `WORDPICK_DEEPSEEK_API_KEY` → `UserDefaults.deepseekAPIKey`」顺序解析，全缺返回 nil 且不得发起网络请求。证据：CI Stage 2 覆盖四级优先级与全缺场景，断言全缺时在线服务不被构造；仓库内 `grep` 无真实 key 字面量。
- [x] 1.6 完成 4a 静态自查：本机只运行 `npx --no-install openspec validate --all --strict`，不运行 Swift；确认 Core 新增文件无网络 API、无硬编码 key、模型全部 `Sendable`。证据：本机 validate 9 passed / 0 failed（归档后为 11 条规格），CI Stage 1 / 2 全绿，报告中列出新增测试数与文件清单。

## 4b iOS 接入、点句交互与 T06

- [x] 2.1 实现 `DeepSeekTutorService`：`POST https://api.deepseek.com/v1/chat/completions`、`model = deepseek-chat`、`stream = false`，`URLSession` async/await，20 秒超时；请求体含 system 提示词 + 历史 + 当前句，要求模型只输出固定 JSON；响应解析失败或 `choices` 为空映射为 `TutorError.decoding` / `.emptyCompletion`。证据：CI Stage 4 编译通过，单测断言请求方法 / URL / `model` / 消息顺序 / 超时设置，且日志与错误描述不含 key。
- [x] 2.2 抽象 `TutorTransport` 并实现 `URLProtocol` stub 测试：覆盖 HTTP 200 正常 JSON、4xx、5xx、超时、非法 JSON、空 `choices` 六类；线上错误映射到 `TutorError` 具体分支且全部可降级。证据：CI Stage 2 六类用例 passed，测试进程无真实网络请求（可断言 `URLProtocol` 拦截计数）。
- [x] 2.3 `AppDependencies` 组合根接入：有 key 时构造在线服务并以离线服务作为失败降级，无 key 时直接用离线服务；在线、离线都包成同一个 `TutorService` 供 UI 消费，缓存注入内存实现。证据：CI Stage 4 编译通过，`grep` 确认 View 层不直接构造任何 `TutorService` 实现。
- [x] 2.4 `HomeViewModel` 在标注后于后台任务生成 `sentences`，新增 `selectSentence(containingTokenIndex:)` 与 `selectedSentenceIndex`；`TutorViewModel`（`@MainActor` + `ObservableObject`）按 `idle → loading → ready → failed` 发布讲解状态，维护 `conversationId` 与最近 6 条消息。证据：CI Stage 4 通过，静态自查 View 不含讲解拼装或词典查询逻辑。
- [x] 2.5 UI：结果页点 `wordBox_N` 选中所在句并高亮，出现 `explainButton`；讲解卡片按 `explanationCard` / `explanationGrammar` / `explanationSemantic` / `explanationDifficultWords` / `explanationSource` 暴露 identifier，来源文案为「AI 讲解」或「离线降级」；不给父容器新增 accessibility identifier。证据：CI T04 / T05 仍 passed，`grep` 确认 `wordBox_N` identifier 未改且无新增父级 identifier。
- [x] 2.6 新增 UI 测试 T06：复用 `page-01.png` 绝对路径注入，等 `recognitionSummary`（最多 120 秒）→ 点 `wordBox_0` → 等 `explainButton` → 点击 → 断言 `explanationCard` 出现且 `explanationSource` 文本为「离线降级」，附 `t06-ai-tutor` 截图与失败 UI 树；不断言难词条数或任何模型文本，T01–T05 断言语义不变。证据：CI Stage 5 显示 T01–T06 全部 passed，T06 有耗时记录，失败诊断代码可审查。

## 4c 整批验收

- [x] 3.1 推送后完成整批验收：OpenSpec strict validate 0 failed，CI 六阶段全绿，`evaluation-report` 与 `ui-screenshots` artifact 正常；人工打开 T06 截图核对选句高亮、卡片分区、来源标签与离线难词内容；另在本机配 key 手工验证一次在线讲解（结果不入库、不截图入库）。证据：CI run ID / 链接、T06 耗时、artifact 文件名、人工核对结论与在线抽查记录（脱敏，不含 key）。完成：CI run 46592947121 六阶段全绿（Stage 2 单测 94 例、Stage 5 UI 测试 7 例，T06 23.05s passed），`evaluation-report` 与 `ui-screenshots` artifact 正常，OpenSpec 12 passed / 0 failed；T06 截图核对通过（点句高亮、卡片分区、来源标签、离线难词内容均正常）。**已知事项**：在线讲解因本机无 macOS 环境未做手工抽查，延期到实验室演示前补验。
