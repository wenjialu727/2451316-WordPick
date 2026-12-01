# demo-dataset Specification

## Purpose
Defines how demonstration sample pages are added to the dataset: which files are collected, how their ground truth is bounded, how the demo picks a page, and how provenance and licensing are recorded.

## Requirements

### Requirement: Real photographed pages are collected into the dataset

数据集 SHALL 收录至少一张真实拍摄的公开素材页面（外刊或教材），与既有十页合成页并列存放，供演示与评测共用。

#### Scenario: Real page is present and readable

- **WHEN** 检查数据集图片目录
- **THEN** 除十页合成页外还存在至少一张真实拍摄页面，且评测脚本能正常读取

#### Scenario: Real page has a ground truth entry

- **WHEN** 评测脚本按 `ground-truth.json` 加载图片列表
- **THEN** 新增的真实页面出现在图片列表中，并带有实际宽高

### Requirement: Ground truth only records verified content

新增页面的真值 SHALL 只包含人工逐行核对过的内容；无法核对的部分 MUST 标记为 `unknown` 或不写入，MUST NOT 臆造词边界与文本。

#### Scenario: Unverified lines are marked unknown

- **WHEN** 检查新增页面的真值条目
- **THEN** 未核对的行标记为 `unknown`，已核对的行文本与位置可对照原图复现

#### Scenario: Evaluation skips unknown entries

- **WHEN** 评测脚本处理含 `unknown` 行的页面
- **THEN** 跳过这些行，不把其计入准确率分母

### Requirement: Provenance and licensing are recorded

新增图片的来源、许可与获取日期 SHALL 记录在数据集的来源说明文件中。

#### Scenario: Source file lists each real image

- **WHEN** 打开数据集来源说明
- **THEN** 每张真实图片都有来源与许可条目，并注明获取日期

### Requirement: Demo page selection is documented, not hardcoded

演示用页 SHALL 由演示脚本文档指定；应用代码 MUST NOT 硬编码某一张具体图片作为演示入口。

#### Scenario: Demo script names the pages

- **WHEN** 打开演示脚本文档
- **THEN** 明确列出主流程用页与备用页

#### Scenario: Application code contains no demo-only image path

- **WHEN** 检查应用代码
- **THEN** 除既有测试用种子图片参数外，不存在硬编码的演示图片来源
