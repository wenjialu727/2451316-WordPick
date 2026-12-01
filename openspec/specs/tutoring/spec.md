# tutoring Specification

## Purpose
Defines a provider-agnostic sentence tutoring contract: structured explanation models that both online and offline implementations can produce, deterministic sentence assembly from OCR word tokens, follow-up context handling, a cache seam reserved for later demo reuse, and typed tutor failures.

## Requirements

### Requirement: Explanations are structured and provider-independent

系统 SHALL 以供应商无关的 `TutorService` 协议提供讲句能力，输入一次讲解请求并输出结构化 `Explanation`，至少包含语法要点列表、语义解读文本、难词列表、来源标记与会话标识；UI MUST 只通过该协议取得讲解，不得直接依赖任何具体供应商类型。

#### Scenario: Structured explanation is returned

- **WHEN** 调用方用一句话请求讲解，且实现成功返回
- **THEN** 结果为包含语法要点列表、语义解读、难词列表、来源标记与会话标识的结构化模型，可直接按区块渲染

#### Scenario: UI depends only on the protocol

- **WHEN** 检查 View 层的依赖
- **THEN** 其中只出现 `TutorService` 协议与展示模型，不出现任何在线或离线实现的具体类型

### Requirement: Trouble words carry verified or absent band information

难词条目 SHALL 包含词形与释义；当该词已在词表分级中得到 band 时 SHALL 携带该 band，未得到时 MUST 留空，不得推断或补写词级。

#### Scenario: Known band is attached

- **WHEN** 难词在词表分级中已有 band
- **THEN** 该难词条目的 band 等于分级结果

#### Scenario: Unknown band stays empty

- **WHEN** 难词没有可核验的 band
- **THEN** 该条目 band 为空，而不是被赋予 `unknown` 之外的猜测值或默认考试级别

### Requirement: Sentences are assembled deterministically from OCR tokens

系统 SHALL 用确定性规则把 `[WordToken]` 组装为可选择的句子集合：按词框垂直位置聚行、行内按水平位置排序、依句末标点切句，并为每句记录其包含的原始 token 索引区间；同一输入 MUST 始终得到相同的切分与顺序，且该规则 MUST NOT 依赖平台语言模型。

#### Scenario: Single line with two sentences splits at terminal punctuation

- **WHEN** 同一行词元包含两个以句号结尾的句子
- **THEN** 输出两个句子，句末标点保留在各自句内

#### Scenario: Token index range matches the source tokens

- **WHEN** 从输出句子反查其索引区间
- **THEN** 该区间内的原始 token 依次拼出的内容与句子文本一致

#### Scenario: Empty input yields no sentences

- **WHEN** 输入为空词元数组
- **THEN** 输出为空句子数组，不产生空句

### Requirement: Follow-up questions carry in-memory conversation context

追问 SHALL 复用同一会话标识，并在请求中携带有限条数的历史消息；会话上下文 MUST 只存在于内存，不得写入磁盘或随生词本持久化。

#### Scenario: Follow-up includes recent history

- **WHEN** 用户在同一会话内追问
- **THEN** 请求携带同一会话标识与最近的有限条历史消息

#### Scenario: Context is dropped on exit

- **WHEN** 用户离开结果页后重新发起讲解
- **THEN** 新请求使用新的会话标识，不包含上一次的对话历史

### Requirement: Explanation caching is an interface only in this change

系统 SHALL 定义讲解缓存协议与缓存键（句内容 + 供应商标识），并只提供内存实现；本变更 MUST NOT 引入讲解结果的磁盘持久化。

#### Scenario: Cache hit returns the stored explanation

- **WHEN** 同一缓存键先存储再查询
- **THEN** 查询返回此前存储的讲解

#### Scenario: Cache miss returns nothing

- **WHEN** 查询一个从未存储的缓存键
- **THEN** 返回空，不抛出错误

### Requirement: Tutor failures are explicit and typed

讲解失败 SHALL 映射为可区分的错误类型，至少区分缺少密钥、网络传输失败、超时、HTTP 状态异常、响应解析失败与空回复；调用方 MUST 能据错误类型决定是否降级。

#### Scenario: Distinct failures are distinguishable

- **WHEN** 发生缺少密钥、超时与 HTTP 500 三种情况
- **THEN** 三者分别对应不同的错误分支，而不是统一成一个不透明错误

#### Scenario: Failure does not surface raw payload

- **WHEN** 讲解失败并把错误呈现给用户或写入日志
- **THEN** 输出不含 API key，也不含完整请求体或响应体
