# vocab-marking Specification

## Purpose
Defines how recognized word tokens become deterministic vocabulary annotations, how basic and exam bands drive new-word decisions, and how the F1 result page exposes band highlighting and an accessible new-word count.

## Requirements

### Requirement: Word tokens receive aligned vocabulary annotations

标注服务 SHALL 消费 `word-ocr` 输出的 `[WordToken]`，并按输入顺序为每个词元返回原始 `text`、原始 `boundingBox`、还原后的 `lemma`、`band`（`data-model` 的 `WordBand`）与 `isNewWord`；标注 MUST NOT 增删、合并或重排词元。

#### Scenario: Annotation preserves every token and its geometry

- **WHEN** 输入包含两个具有不同文本与词框的词元
- **THEN** 输出仍包含两个同序标注，且各自的原始文本和词框与输入完全相同

#### Scenario: Empty OCR output produces empty annotations

- **WHEN** 输入词元数组为空
- **THEN** 输出标注数组为空，生词数为 0，且不抛出错误

### Requirement: Basic and exam bands resolve deterministically

对同一归一化 `lemma` 与同一份内置词表，标注服务 SHALL 返回相同 band。属于基础词表的词 SHALL 标为 `basic`；其余词 SHALL 按 `cet4`、`cet6`、`ielts`、`c2` 的固定优先级返回首个明确命中的考试词表 band；所有词表均未命中时 SHALL 标为 `unknown`。

#### Scenario: Basic membership wins over every exam tag

- **WHEN** 一个词同时出现在基础词表与任一考试词表
- **THEN** 其 band 为 `basic`

#### Scenario: Multiple exam memberships use fixed precedence

- **WHEN** 一个非基础词同时出现在 `cet6` 与 `ielts` 词表
- **THEN** 其 band 为 `cet6`，且重复标注结果一致

#### Scenario: A word absent from every list is unknown

- **WHEN** 还原后的词不在基础词表或任何已导入考试词表中
- **THEN** 其 band 为 `unknown`，MUST NOT 根据拼写、长度或主观难度猜测其他 band

#### Scenario: C2 requires an explicit source membership

- **WHEN** 一个词没有来自已核验数据源的明确 `c2` 成员标记
- **THEN** 标注服务 MUST NOT 仅凭词频、稀有程度或其他考试标签把它标为 `c2`

### Requirement: Every non-basic band is a new-word candidate

标注服务 SHALL 将 `basic` 词的 `isNewWord` 设为 `false`，并将 `cet4`、`cet6`、`ielts`、`c2` 与 `unknown` 词的 `isNewWord` 设为 `true`。

#### Scenario: Basic word is not highlighted as new

- **WHEN** 一个标注结果的 band 为 `basic`
- **THEN** 其 `isNewWord` 为 `false`

#### Scenario: Unknown word is highlighted as new by default

- **WHEN** 一个标注结果的 band 为 `unknown`
- **THEN** 其 `isNewWord` 为 `true`

### Requirement: Result overlay encodes band and emphasizes new words

结果页 SHALL 为每个标注词元保留原词框位置，按 band 使用可区分的描边颜色，并为所有 `isNewWord = true` 的词框增加明显填充或加粗效果；`basic` 词框 SHALL 使用中性的非高亮样式。

#### Scenario: New and basic words have distinct visual treatment

- **WHEN** 结果页同时包含一个基础词与一个非基础词
- **THEN** 非基础词框具有可见的生词高亮效果，而基础词框保持中性样式

#### Scenario: Unknown word receives the unknown style and new-word emphasis

- **WHEN** 结果页包含 band 为 `unknown` 的词
- **THEN** 该词框使用独立的未知词颜色，并呈现生词高亮效果

### Requirement: Word box accessibility identity remains stable

加入标注后，每个词框 SHALL 继续使用与输入顺序对应的 `wordBox_N` accessibility identifier，并 SHALL 以原始词元文本作为 accessibility label；任何父容器 MUST NOT 设置会覆盖这些子元素 identifier 的 accessibility identifier。

#### Scenario: Existing word box queries still resolve after marking

- **WHEN** 一张种子图识别完成且至少产生两个词元
- **THEN** `wordBox_0` 与 `wordBox_1` 仍可被 UI 测试查询，label 分别等于对应原始词元文本

### Requirement: Result summary reports the new-word count

结果页 SHALL 显示文本“生词 N 个”，其中 N 等于当前标注结果中 `isNewWord = true` 的数量；该统计文本 SHALL 使用 accessibility identifier `newWordSummary`。

#### Scenario: Summary count matches annotations

- **WHEN** 当前标注结果中有 N 个生词候选
- **THEN** `newWordSummary` 可见，且其文本为“生词 N 个”

#### Scenario: Seeded UI test does not assume exact OCR text

- **WHEN** UI 测试通过既有种子图入口进入结果页
- **THEN** 测试只断言 `newWordSummary` 出现且 N 为非负整数，MUST NOT 断言 OCR 的精确词序列、固定 N 或词框颜色值
