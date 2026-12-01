# ai-provider Specification

## Purpose
Defines the DeepSeek chat completions adapter for sentence tutoring: an OpenAI-compatible request shape, runtime-only API key injection, an injectable transport so unit tests never touch the network, strict parsing of model output, and time-bounded classified failures.

## Requirements

### Requirement: Requests use the OpenAI-compatible chat completions shape

在线讲解 SHALL 以 POST 请求发送到 `https://api.deepseek.com/v1/chat/completions`，请求体 MUST 为 OpenAI 兼容的 chat completions 结构，包含 `model`（取固定对话模型标识）、`messages` 与显式关闭流式的字段；`messages` SHALL 由系统提示词、已有历史消息与当前句子依序组成。

#### Scenario: Request targets the correct endpoint and model

- **WHEN** 在线服务发起一次讲解请求
- **THEN** 请求方法为 POST，URL 为该 chat completions 地址，请求体的模型字段为约定的对话模型

#### Scenario: Message order is system, history, current sentence

- **WHEN** 会话中已有历史消息并追加新的追问
- **THEN** 请求的消息序列依次为系统提示词、历史消息、当前句子

### Requirement: Streaming is disabled for this change

在线请求 MUST 显式关闭流式返回，响应 SHALL 按一次性完整 JSON 解析；本变更 MUST NOT 依赖增量事件流。

#### Scenario: Non-streaming response is parsed as a whole

- **WHEN** 服务端返回一次性完整响应体
- **THEN** 适配器按完整 JSON 解析出回复内容，不等待任何后续分片

### Requirement: API key comes from runtime configuration only

系统 SHALL 按「启动参数 → 环境变量 → 应用偏好存储」的顺序解析密钥，先命中者生效；三者皆缺时 MUST 视为未配置并不发起网络请求；仓库、测试与持续集成配置 MUST NOT 包含真实密钥。

#### Scenario: Highest priority source wins

- **WHEN** 启动参数与环境变量同时提供密钥
- **THEN** 使用启动参数中的值

#### Scenario: Missing key skips the network entirely

- **WHEN** 三种配置来源都没有密钥
- **THEN** 不构造也不调用在线请求，直接走离线路径

#### Scenario: Secret is never logged

- **WHEN** 在线请求成功或失败并记录日志
- **THEN** 日志与错误描述中不出现密钥值，也不出现完整请求体

### Requirement: Transport is injectable and tests never use the network

在线适配器 SHALL 通过可注入的传输抽象发送请求，使单元测试能用自定义协议拦截器返回固定响应；自动化测试 MUST NOT 发起真实网络请求。

#### Scenario: Stubbed transport intercepts the request

- **WHEN** 单元测试注入拦截器并触发一次讲解
- **THEN** 拦截器捕获到该请求，测试进程不产生真实网络流量

#### Scenario: Injected failure is propagated as a typed error

- **WHEN** 拦截器返回 HTTP 状态异常或无法解析的响应体
- **THEN** 适配器返回对应的分类错误，而不是抛出未处理异常

### Requirement: Model output is parsed strictly and never partially displayed

模型回复 SHALL 被解析为约定的结构化讲解；解析失败、字段缺失到无法构成结构、或回复为空时 MUST 返回分类错误并交由上层降级，MUST NOT 把半解析或原始文本直接展示给用户。

#### Scenario: Well-formed JSON reply becomes a structured explanation

- **WHEN** 模型返回符合约定字段的 JSON 回复
- **THEN** 适配器产出结构化讲解，来源标记为在线

#### Scenario: Malformed reply is rejected

- **WHEN** 模型返回不是约定 JSON 的文本
- **THEN** 适配器返回解析失败错误，不把该文本当作语义解读展示

#### Scenario: Empty choices are rejected

- **WHEN** 响应的候选列表为空
- **THEN** 适配器返回空回复错误

### Requirement: Requests are time-bounded and not retried automatically

在线请求 SHALL 设置明确的超时上限，超时 MUST 归类为超时错误；适配器 MUST NOT 自动重试，重试由调用方显式触发。

#### Scenario: Timeout yields a timeout error

- **WHEN** 请求超过约定时长仍未完成
- **THEN** 适配器返回超时错误并结束本次请求

#### Scenario: No implicit retry

- **WHEN** 一次请求失败
- **THEN** 适配器不再自行发起第二次请求，由上层决定是否重试
