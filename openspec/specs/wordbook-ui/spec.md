# wordbook-ui Specification

## Purpose
Defines what the word book tab shows, how words enter it from OCR results, how duplicates are avoided, and what the empty state looks like.

## Requirements

### Requirement: Word book lists entries with word, phonetic, band, added date and review state

生词本 SHALL 以列表展示每个条目，至少包含词形、音标、band 徽标、加入时间与复习状态；字段缺失时 SHALL 留空或显示占位说明，MUST NOT 编造音标或释义。

#### Scenario: Entry shows all required fields

- **WHEN** 生词本中有一个带音标与 band 的条目
- **THEN** 该行同时显示词形、音标、band 徽标、加入时间与复习状态

#### Scenario: Missing fields stay empty

- **WHEN** 条目没有音标或释义
- **THEN** 对应位置为空或占位说明，不显示虚构内容

### Requirement: Words are added from the selected sentence in OCR results

结果页 SHALL 提供「加入生词本」入口，作用域为当前选中句内被判定为生词（`isNewWord`）的词；未选中句子时该入口 MUST 不可用。

#### Scenario: Selected sentence adds only new words

- **WHEN** 用户选中一句并点击加入生词本
- **THEN** 只把该句中被判定为生词的词加入，句中基础词不加入

#### Scenario: No selection disables the action

- **WHEN** 结果页尚未选中任何句子
- **THEN** 加入生词本入口不可点击

#### Scenario: Added count is reported

- **WHEN** 一次加入操作完成
- **THEN** 界面显示本次实际加入的条目数量

### Requirement: Duplicates are removed by lemma

加入操作 SHALL 以 lemma 为去重键：同一批内重复的词只加入一次，已存在于生词本中的 lemma MUST 被跳过。

#### Scenario: Repeated lemma in one batch is added once

- **WHEN** 同一句中出现两次同一 lemma 的生词
- **THEN** 生词本中只新增一条该 lemma 的条目

#### Scenario: Existing lemma is skipped

- **WHEN** 某 lemma 已在生词本中
- **THEN** 再次加入时该词被跳过，不产生重复条目

### Requirement: Empty word book keeps an explicit empty state

生词本为空时 SHALL 展示空态说明与进入拍摄的引导，MUST NOT 展示伪造的示例条目。

#### Scenario: Empty state is shown when there are no entries

- **WHEN** 生词本没有任何条目
- **THEN** 显示空态说明，而不是空列表或示例数据

### Requirement: Single entries can be removed

用户 SHALL 能删除生词本中的单条条目，删除后列表与计数 SHALL 立即刷新。

#### Scenario: Deleting an entry updates the list

- **WHEN** 用户删除某条条目
- **THEN** 该行从列表消失且生词本计数减少
