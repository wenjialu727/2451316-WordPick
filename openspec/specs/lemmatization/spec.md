# lemmatization Specification

## Purpose
Defines a deterministic and replaceable English lemmatization contract for OCR surface forms, including normalization, verified handling of common inflections, conservative unknown-word fallback, and platform-specific precision without losing testability.

## Requirements

### Requirement: Surface forms normalize before lemmatization

词形还原 SHALL 先去除首尾空白与约定的常见英文首尾句读，并将 ASCII 大写字母统一转为小写；词内部的连字符与撇号 SHALL 保留，不得在校验前拆成多个词。

#### Scenario: Capitalization and surrounding punctuation are normalized

- **WHEN** 输入为带首字母大写并以后置英文句号结尾的词形
- **THEN** 用于还原与查表的表面词形为小写且不含该句号

#### Scenario: Internal apostrophe or hyphen survives normalization

- **WHEN** 输入包含词内部撇号或连字符
- **THEN** 归一化结果仍保留该内部字符，且不产生额外词元

### Requirement: Lemmatizer is deterministic and replaceable

系统 SHALL 提供同步的 `Lemmatizer` 协议，输入表面词形并输出一个 lemma；同一实现、同一输入与同一内置词表 SHALL 始终产生相同结果，且 Core 的默认实现 MUST 能脱离 iOS UI 与网络独立单测。

#### Scenario: Repeated calls return the same lemma

- **WHEN** 同一 `Lemmatizer` 实例对同一词形执行多次还原
- **THEN** 每次返回值完全一致

#### Scenario: A test lemmatizer can be injected

- **WHEN** 调用方提供一个已知映射的测试用 `Lemmatizer`
- **THEN** 下游标注服务只通过该协议取得 lemma，不依赖具体平台实现

### Requirement: Known base forms and verified source mappings take precedence

若数据源提供该变形到原形的明确映射，系统 SHALL 优先采用该映射；若没有此类映射，且归一化词形本身已存在于内置词典或词表，词形还原 SHALL 保持该词形不变。取得上述可靠答案后 MUST NOT 继续套用可能改变词义的后缀规则。

#### Scenario: A known base form is not over-stemmed

- **WHEN** 输入本身就是内置词典中的原形、没有指向其他原形的来源映射，且其词尾碰巧类似 `ed` 或 `ing`
- **THEN** 返回该原形本身，而不是删除词尾后的字符串

#### Scenario: A verified irregular mapping beats suffix rules

- **WHEN** 输入是不规则变形，且已核验来源明确记录其 lemma
- **THEN** 返回来源记录的 lemma，不使用通用后缀猜测结果

### Requirement: Common inflection rules produce verified candidates

规则实现 SHALL 以固定顺序处理常见复数与动词屈折，至少覆盖 `s` / `es`、`ies`、 `ed` 与 `ing`，包括必要的去双写辅音和还原词尾 `e` 候选；任何变换候选 SHALL 经内置词表或来源映射验证后才能返回。

#### Scenario: Ies plural returns to a verified y-ending lemma

- **WHEN** 输入为 `cities`，且 `city` 在内置词表中
- **THEN** 返回 `city`

#### Scenario: Es plural returns to a verified base lemma

- **WHEN** 输入为 `boxes`，且 `box` 在内置词表中
- **THEN** 返回 `box`

#### Scenario: Ed form returns to a verified base lemma

- **WHEN** 输入为 `played`，且 `play` 在内置词表中
- **THEN** 返回 `play`

#### Scenario: Ing form restores a verified double-consonant base

- **WHEN** 输入为 `running`，且 `run` 在内置词表中
- **THEN** 返回 `run`

#### Scenario: Ing form restores a verified silent-e base

- **WHEN** 输入为 `making`，且 `make` 在内置词表中
- **THEN** 返回 `make`

### Requirement: Unresolved forms fall back conservatively

当直接命中、来源映射与全部规则候选都无法给出已验证 lemma 时，词形还原 SHALL 返回归一化后的原始词形，MUST NOT 返回未经词表验证的截断字符串，也 MUST NOT 编造词义或词级。

#### Scenario: Unknown inflection remains unchanged after normalization

- **WHEN** 一个未知词形似含常见后缀，但所有候选均不在内置词表或来源映射中
- **THEN** 返回归一化后的原词形，供下游标为 `unknown`

### Requirement: Platform precision retains the deterministic rule fallback

iOS 层 SHALL 能注入更精确的平台 `Lemmatizer`；平台实现未返回可用 lemma 或返回未通过词表验证的结果时 SHALL 回退到规则实现，且该回退路径 SHALL 用测试替身做确定性验证。

#### Scenario: Empty platform result uses the rule implementation

- **WHEN** 注入的平台实现对一个可规则还原的词形返回空结果
- **THEN** 最终结果等于规则实现返回的已验证 lemma

#### Scenario: Unverified platform result is not accepted blindly

- **WHEN** 平台实现返回一个不在内置词表且没有来源映射支持的字符串
- **THEN** 系统丢弃该结果并执行规则回退，不直接用于分级
