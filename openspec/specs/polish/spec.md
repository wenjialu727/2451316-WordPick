# polish Specification

## Purpose
Defines presentation-level finishing work for the demo: result page reachability and scrolling, consistent wording across empty states, statistics and buttons, review summary presentation, and the English repository README.

## Requirements

### Requirement: Result page actions are reachable without manual scrolling

结果页在识别完成后 SHALL 让讲解入口与加入生词本入口处于可见或一屏可达范围内；统计行 MUST NOT 被卡片遮挡。

#### Scenario: Actions visible after selecting a sentence

- **WHEN** 用户在结果页选中一句
- **THEN** 讲解入口与加入生词本入口无需反复滚动即可点击

#### Scenario: Statistics row stays readable

- **WHEN** 讲解卡片展开后
- **THEN** 识别词数、词框数与生词数的统计行仍可读

### Requirement: Wording is consistent across surfaces

生词本空态、结果页统计与复习结束统计 SHALL 使用一致的数量口径与文案风格；按钮文案 MUST 统一为动宾结构。

#### Scenario: Statistics use the same wording pattern

- **WHEN** 检查结果页统计与复习结束统计
- **THEN** 数量表述采用同一句式，不出现同义不同词

#### Scenario: Buttons follow verb-object wording

- **WHEN** 检查主要操作按钮文案
- **THEN** 均为动宾结构短语

### Requirement: Review summary presents the session result

复习结束时 SHALL 展示本次统计（总数与三档评分分布），并提供返回入口。

#### Scenario: Summary shows counts

- **WHEN** 一轮复习的最后一张卡片完成自评
- **THEN** 显示本次总数与认识 / 模糊 / 不认识的数量

#### Scenario: Summary offers a way back

- **WHEN** 用户在统计页点击返回
- **THEN** 回到复习入口并刷新待复习数量

### Requirement: Repository README describes the project in English

仓库根目录 SHALL 提供英文 README，包含项目简介、三项核心功能、技术栈、CI 徽章、界面截图、运行说明与提交物清单。

#### Scenario: README covers required sections

- **WHEN** 打开 README
- **THEN** 简介、功能、技术栈、徽章、截图、运行说明、提交物清单均可找到

#### Scenario: Badge points to the real workflow

- **WHEN** 检查 README 中的 CI 徽章
- **THEN** 徽章链接指向本仓库实际存在的 workflow

#### Scenario: Screenshots come from real runs

- **WHEN** 检查 README 中的截图引用
- **THEN** 图片文件存在于仓库内，且取自真实运行产出的界面截图
