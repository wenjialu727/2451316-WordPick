# demo-walkthrough Specification

## Purpose
Defines the end-to-end demonstration walkthrough test: which stages it covers, what it is allowed to assert, how it stays deterministic without a network key, and what evidence it must leave on failure.

## Requirements

### Requirement: One test covers the full usage loop

自动化 UI 测试 SHALL 覆盖一条完整链路：种子图识别 → 点词选句 → 请求讲解 → 加入生词本 → 生词本可见新词 → 复习完成一轮自评。

#### Scenario: Recognition produces word boxes

- **WHEN** 以种子图片启动并等待识别完成
- **THEN** 识别摘要出现，且至少一个词框元素可点

#### Scenario: Selecting a word enables explanation

- **WHEN** 点击某个词框
- **THEN** 讲解入口出现并可点击

#### Scenario: Explanation card appears

- **WHEN** 点击讲解入口
- **THEN** 讲解卡片与其来源标注出现

#### Scenario: Word is added to the word book

- **WHEN** 点击加入生词本
- **THEN** 加入提示出现，生词本列表中出现对应词条

#### Scenario: Review round completes

- **WHEN** 在复习页开始复习并完成一次自评
- **THEN** 卡片翻面成功并推进到下一张或显示本次统计

### Requirement: Walkthrough runs on the offline path deterministically

端到端测试 SHALL 在无网络密钥的环境下确定性通过，讲解来源断言为离线降级；MUST NOT 依赖真实模型输出。

#### Scenario: Source label shows offline fallback

- **WHEN** 端到端测试在 CI 无密钥环境运行
- **THEN** 讲解卡片来源标注为离线降级

#### Scenario: No network dependency in the assertion

- **WHEN** 检查端到端测试的断言
- **THEN** 不存在对网络请求成功、模型文本或缓存命中的依赖

### Requirement: Assertions target element presence, not content quality

端到端测试 MUST 只断言关键界面标识符的出现先后；MUST NOT 断言 OCR 精确文本、难词数量、模型措辞或调度间隔数值。

#### Scenario: Assertions reference identifiers only

- **WHEN** 检查端到端测试代码
- **THEN** 断言对象是标识符与数量关系，不含固定文本内容比对

#### Scenario: Timing budgets are generous

- **WHEN** 端到端测试等待识别完成
- **THEN** 识别步骤允许较长等待，后续步骤各自有较短等待上限

### Requirement: Failures leave diagnostic evidence

端到端测试在任一阶段失败时 SHALL 附加当前界面截图与界面层级描述，便于离线排查。

#### Scenario: Failure attaches screenshot and hierarchy

- **WHEN** 端到端测试在某个阶段断言失败
- **THEN** 测试结果中带有该阶段命名的截图附件与界面层级文本
