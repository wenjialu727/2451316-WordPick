# sample-dataset Specification

## Purpose
Defines the committed sample dataset used to evaluate OCR: synthetic rendered reading pages whose word boxes are recorded by the renderer itself, plus a reproducible Python generator.

## Requirements

### Requirement: Versioned sample dataset

仓库 SHALL 包含 `dataset/` 目录：8–12 张合成渲染的雅思风格英文阅读页 PNG，以及一份由生成脚本产出的 `ground-truth.json`（记录每图的词级文本与归一化框）。

#### Scenario: Dataset is complete

- **WHEN** 仓库被克隆
- **THEN** `dataset/images/` 中有 8–12 张 PNG 页面，且 `dataset/ground-truth.json` 为每张图列出词级文本与框

### Requirement: Ground truth recorded at render time

ground truth SHALL 由渲染脚本在布局时直接记录（渲染器知道每个词的位置），MUST NOT 使用事后人工估算的标注。

#### Scenario: Boxes match rendered layout

- **WHEN** 一张页面由其布局模型渲染出来
- **THEN** 对应的真值框就是该词在渲染时的布局矩形

### Requirement: Reproducible Python generator

生成脚本 SHALL 使用 Python（Pillow），SHALL 使用自拟英文文本（无版权内容），并 SHALL 能在 Windows 上运行。

#### Scenario: Script regenerates the dataset

- **WHEN** 在 Windows 上以已安装 Pillow 的环境运行生成脚本
- **THEN** 它确定性地写出页面 PNG 与 `ground-truth.json`

### Requirement: Scripts and data versioned without LFS

生成脚本与生成的数据 SHALL 一并入库，PNG 保持小体积，且 MUST NOT 需要 Git LFS。

#### Scenario: No LFS pointer files

- **WHEN** 数据集被提交
- **THEN** PNG 以普通文件存储，不存在 LFS 指针文件
