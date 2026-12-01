# offline-fallback Specification

## Purpose
Defines the degraded tutoring path used when the online provider is unavailable or unconfigured: fallback triggers, construction of a structured explanation from the already-verified offline dictionary, an explicit degraded-source label, and a hard ban on fabricating language data when coverage is empty.

## Requirements

### Requirement: Offline tutor activates whenever the online path is unusable

系统 SHALL 在以下任一情况下改用离线讲解：未配置密钥、在线请求发生传输失败、超时、HTTP 状态异常、响应解析失败或空回复；该降级 MUST NOT 要求用户手动切换或重启应用。

#### Scenario: Missing key selects the offline path

- **WHEN** 应用启动时没有任何密钥配置
- **THEN** 讲句直接使用离线实现，不发起网络请求

#### Scenario: Online failure degrades transparently

- **WHEN** 在线请求返回传输失败或超时
- **THEN** 同一次讲句操作以离线结果完成，用户不需要再次点击

### Requirement: Offline explanations are built only from verified dictionary data

离线讲解 SHALL 对句内词做与标注一致的归一化与词形还原，再查询已核验的离线词典；命中词条的中文释义、音标与词性 SHALL 原样取自词典数据，未收录的词与空字段 MUST 跳过，MUST NOT 补写、翻译或推测。

#### Scenario: Dictionary-backed words become trouble words

- **WHEN** 句内若干词在离线词典中命中且带有释义
- **THEN** 这些词进入难词列表，释义与词典条目一致

#### Scenario: Unlisted words are skipped

- **WHEN** 句内某词未收录于离线词典
- **THEN** 该词不出现在难词列表中，也不生成任何替代释义

#### Scenario: Missing fields stay empty

- **WHEN** 命中词条缺少音标或词性
- **THEN** 对应字段为空，不填占位文本

### Requirement: Offline explanations do not invent grammar analysis

离线讲解 MUST NOT 生成语法结构要点；其语法要点集合 SHALL 为空，语义解读 SHALL 使用固定说明文案指明这是离线结果。

#### Scenario: Grammar section is empty offline

- **WHEN** 离线讲解结果被渲染
- **THEN** 语法要点列表为空，UI 显示无语法分析的占位说明

#### Scenario: Semantic section is a fixed notice

- **WHEN** 离线讲解结果被渲染
- **THEN** 语义解读为固定的离线说明文案，不包含针对该句的分析结论

### Requirement: Degraded results are explicitly labeled

离线讲解 SHALL 在结果中标记为降级来源，UI MUST 以可见文案区分「在线讲解」与「离线降级」，不得让用户误认为看到的是完整 AI 讲解。

#### Scenario: Source label distinguishes offline results

- **WHEN** 展示一份离线讲解
- **THEN** 来源标签显示为离线降级

#### Scenario: Online results are not mislabeled

- **WHEN** 展示一份在线讲解
- **THEN** 来源标签显示为在线讲解，而不是离线降级

### Requirement: Empty coverage is reported instead of fabricated

当整句没有任何词在离线词典中命中时，系统 SHALL 仍返回结构合法但难词列表为空的离线结果，并 MUST 在界面上明确提示暂无可查证词条。

#### Scenario: No dictionary hit yields an empty but valid result

- **WHEN** 句中所有词都未收录于离线词典
- **THEN** 返回离线来源、空难词列表与固定说明文案，且不抛出错误

#### Scenario: Empty result shows a hint rather than placeholder content

- **WHEN** 渲染难词列表为空的离线讲解
- **THEN** 显示无词条提示，不显示虚构的词、音标或释义
