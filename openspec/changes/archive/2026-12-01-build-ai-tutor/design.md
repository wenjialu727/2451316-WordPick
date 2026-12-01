# Design

## Context

参见 `proposal.md` — Why。C2 产出 `[WordToken]`（`text` + 归一化 `boundingBox`），C3 在其上给出 `[MarkedWordToken]`（`lemma` / `WordBand` / `isNewWord`）与离线 `DictionaryService`。C4 需要在这条链的末端加「讲句」，有三个约束同时成立：

1. **可单测**：CI 无网络、无 API key、无模型；任何依赖真实模型的断言都会变成不稳定测试。
2. **可信**：讲解是模型生成内容，不能与「词典释义」混为一谈；离线兜底必须只用可核验的词典数据。
3. **不翻车**：答辩现场可能断网，互动链路必须有确定性降级路径。

## Goals / Non-Goals

**Goals:**

- 讲解能力对 UI 只暴露一个协议，在线与离线实现可互换。
- 在线路径的请求 / 响应映射、错误分类、超时全部可用 `URLProtocol` 在单测中确定。
- 离线路径完全基于 C3 已审查的词典资源，可确定性断言。
- 句子选择在 Core 中完成且确定，UI 只消费结果。
- T06 在无 key 的 CI 上稳定通过，不依赖网络与模型输出。

**Non-Goals:**

- 不做流式（SSE）逐字输出；C4 用一次性响应，减少状态机复杂度。
- 不做会话持久化、不做多轮长对话管理；追问仅在当前页面生命周期内有效。
- 不做讲解结果落盘缓存（只留接口，C6 再用）。
- 不做语音查词、不做写作批改。
- 不把模型输出当作词典释义展示；不把任何模型文本写入词典资源。

## Decisions

### 1. 讲解契约与供应商解耦

定义 `TutorService` 协议：

```swift
public protocol TutorService: Sendable {
    func explain(_ request: TutorRequest) async throws -> Explanation
}

public struct TutorRequest: Sendable, Equatable {
    public let sentence: String
    public let conversationId: UUID
    public let history: [TutorMessage]
}

public struct Explanation: Sendable, Equatable {
    public let conversationId: UUID
    public let grammarPoints: [GrammarPoint]
    public let semanticReading: String
    public let difficultWords: [DifficultWord]
    public let source: ExplanationSource   // .online / .offlineFallback
}

public enum ExplanationSource: String, Sendable { case online, offlineFallback }
```

`GrammarPoint` 为 `title` + `detail`；`DifficultWord` 为 `word` + `meaning` + 可选 `band`（来自 C3 标注，可为 nil）。

**理由**：结构化模型让 UI 布局稳定、让离线实现能产出同样形状的结果、让单测只比较结构而不比较自然语言。备选是让服务返回 Markdown 自由文本，排除——离线兜底无法生成合规 Markdown，且 UI 无法分区渲染。

在线实现的模型输出仍须转成该结构：提示词要求模型返回固定 JSON，解析失败按错误处理并降级，**不把半解析文本直接展示**。

### 2. 句子组装下沉 Core，且必须确定性

C4 不引入 NLTagger 分句，避免平台差异进入 UI 测试。Core 新增确定性组装：

1. 按首个 token 的 `boundingBox` 建立基线：同一行判定用「词框中线与行基线垂直距离 ≤ 行高的 0.6」。
2. 行内按 `minX` 升序排列后拼接；行间插入空格。
3. 以 `. ! ?`（及紧邻的引号）作为句末切分点，句末标点保留在句内。
4. 输出 `[Sentence]`，每句携带 `text` 与原始 token 的索引区间，索引区间用于 UI 反查 `wordBox_N` 高亮。

**理由**：纯函数、无平台依赖，可直接单测；索引区间让「点某个词框 → 选中它所在的句子」在 O(1) 内完成，不需要重新做几何计算。备选是在 View 里做几何聚合，排除——违反「业务逻辑不进 View」。

### 3. DeepSeek 接入：非流式 JSON、可注入 transport、显式超时

- 端点 `POST https://api.deepseek.com/v1/chat/completions`，`model = deepseek-chat`，`stream = false`。
- 请求体：`messages` 由 system 提示词 + 历史 + 当前句组成；system 提示词要求「只输出 JSON，字段为 grammarPoints / semanticReading / difficultWords」，并声明「不得编造音标与词频、不确定就省略」。
- 传输层抽象为 `TutorTransport`（`func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)`）；生产实现用 `URLSession.shared.data(for:)`（技术点 d：async/await + 网络并发），测试实现用 `URLProtocol` 注册的 stub session。
- 单次请求超时 20 秒；不自动重试（重试会放大答辩现场的等待时间），由 UI 提供「重试」按钮。
- 错误分类为 `TutorError`：`missingAPIKey` / `transport` / `timeout` / `httpStatus(Int)` / `decoding` / `emptyCompletion`。分类决定是否降级（前五类全部降级为离线）。

### 4. 密钥注入：只从运行时配置读取，仓库零真实 key

解析顺序（先命中者生效）：

1. 启动参数 `--tutor-api-key <值>`（仅用于本机调试，不写入任何文件）。
2. 环境变量 `WORDPICK_DEEPSEEK_API_KEY`。
3. `UserDefaults` key `deepseekAPIKey`（供设置页后续写入，C4 不提供设置界面）。

三者都没有 → 直接走离线兜底，**不发网络请求**。日志与错误信息 MUST NOT 输出 key；请求体不打印。测试与 CI 一律不配置 key，因此 T06 天然走离线路径。

### 5. 降级：离线讲解只拼装可核验数据

`OfflineTutorService` 输入同一 `TutorRequest`，流程：

1. 对句子做 ASCII 小写归一化与标点剥离，按空白切词。
2. 逐词经 C3 的 `Lemmatizer` 还原，再查 `DictionaryService`。
3. 命中的词取中文释义第一条 + 音标 + 词性，作为 `DifficultWord`；未命中或字段为空的词**跳过**，不补写。
4. `grammarPoints` 在离线模式下返回空数组（不猜测语法）；`semanticReading` 使用固定模板句：「离线模式：以下为句中可查证词条，未提供 AI 语义解读」——模板文本是 UI 文案，不是语言数据。
5. `source = .offlineFallback`。

若整句一个词条都没命中，返回 `.offlineFallback` 且 `difficultWords` 为空，UI 显示「离线模式暂无可查证词条」，不伪造内容。

**理由**：答辩断网时仍能展示真实词典数据，且任何一条展示都可追溯到已审查的 ECDICT 子集。

### 6. 追问上下文：只带内存消息列表

`TutorViewModel` 持有 `[TutorMessage]` 与一个 `conversationId`。追问时把历史 + 新问题一并放入 `TutorRequest.history`，供应商侧不保存状态。会话在离开结果页时丢弃（不落盘、不进生词本）。为避免上下文无限增长，只保留最近 6 条消息。

### 7. 缓存接口留而不用

定义：

```swift
public protocol ExplanationCache: Sendable {
    func cached(for key: ExplanationCacheKey) async -> Explanation?
    func store(_ explanation: Explanation, for key: ExplanationCacheKey) async
}
```

`ExplanationCacheKey` 由句文本哈希 + 供应商标识构成。C4 只提供内存实现（`InMemoryExplanationCache`）并在单测中验证命中 / 未命中；不接持久化，`AppDependencies` 默认注入该内存实现。C6 演示闭环时替换为磁盘实现即可，不需要改 `TutorService`。

### 8. iOS 交互：点词选句 → 讲解卡片

- `HomeViewModel` 在标注完成后追加 `sentences: [Sentence]`（Core 组装，后台任务内完成）。
- 点击 `wordBox_N` 时由 `HomeViewModel.selectSentence(containingTokenIndex:)` 更新 `selectedSentenceIndex`；被选中的句子内的词框加 2pt 外扩高亮环（**不新增父级 accessibility identifier**，沿用 C2 教训）。
- 结果页底部出现 `explainButton`（仅在已选句时可用），点击后 `TutorViewModel.explain(sentence:)`。
- 讲解卡片 identifier 固定为：卡片 `explanationCard`、语法区 `explanationGrammar`、语义区 `explanationSemantic`、难词区 `explanationDifficultWords`、来源标签 `explanationSource`（文案为「AI 讲解」或「离线降级」）。
- `TutorViewModel` 状态机：`idle → loading → ready(Explanation) → failed(TutorError)`；`loading` 时禁用按钮并显示进度。

### 9. 自动测试只验证结构与降级，不断言模型内容

- **句子组装单测**：单行多词、跨行、句末标点切分、索引区间与原 token 对齐、空输入。
- **在线服务单测**：`URLProtocol` stub 覆盖 200 正常 JSON、4xx/5xx、超时、非法 JSON、空 `choices`；断言请求方法 / URL / `model` / 消息序列 / 不泄露 key。
- **离线服务单测**：用 C3 fixture 词典覆盖命中、未命中、字段缺失、全部未命中、`source` 标记。
- **配置单测**：启动参数 > 环境变量 > UserDefaults 的优先级，以及全缺时返回 nil（不触网）。
- **缓存单测**：内存实现命中与未命中。
- **T06**：种子图 → 等 `recognitionSummary` → 点 `wordBox_0` → 等 `explainButton` → 点击 → 等 `explanationCard` 出现并断言 `explanationSource` 文本为「离线降级」，附 `t06-ai-tutor` 截图。不断言难词条目数、不断言任何模型文本。

## Risks / Trade-offs

- **模型输出格式不稳定** → 提示词强约束 JSON + 严格解析 + 解析失败降级；绝不把半成品文本塞进卡片。
- **DeepSeek 可用性 / 限流** → 20 秒超时、不自动重试、按钮重试；失败即降级，用户始终能看到内容。
- **讲解质量不可断言** → 自动测试只覆盖结构与降级，质量由人工抽样与 `ui-screenshots` 验收，不写「断言讲解正确」的测试。
- **key 泄露风险** → 只读运行时配置、不入库、不打印；CI 不配置 key，因此流水线本身不可能泄露。
- **句子组装按几何 + 标点，遇到分栏或双栏页面会串行** → 属于已知限制，C4 只在单栏样本上验证；后续需要版面分析时替换 `SentenceSegmenter` 实现而不改协议。
- **离线讲解信息量低** → 明确标注「离线降级」，避免用户误以为是完整 AI 讲解。

## Migration Plan

1. 先落 Core：`TutorService` / `Explanation` / 句子组装 / 离线实现 / 缓存协议 + 单测（不触网，CI Stage 2 可验）。
2. 再接 iOS：`DeepSeekTutorService`、`TutorViewModel`、讲解卡片、T06；`AppDependencies` 按「有 key → 在线，失败 → 离线；无 key → 离线」组合。
3. 无持久化数据迁移；回滚时移除讲解入口与三个新能力即可，C1–C3 行为不变。
