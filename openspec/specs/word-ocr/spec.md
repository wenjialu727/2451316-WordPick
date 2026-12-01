# word-ocr Specification

## Purpose
Defines word-level text recognition on the corrected page image: accurate English-first recognition, per-word bounding boxes with a top-left normalized coordinate space, basic text cleanup, and pure conversion helpers.

## Requirements

### Requirement: Accurate English-first recognition

管线 SHALL 使用 `VNRecognizeTextRequest`（精确识别级别、以英语为主）对矫正图做文字识别。

#### Scenario: English page yields word tokens

- **WHEN** 一张矫正后的英文页面图被处理
- **THEN** 管线返回非空的词元列表

### Requirement: Word token output shape

管线的输出 SHALL 为 `[WordToken]`，每个词元包含 `text` 与 `boundingBox`；`boundingBox` 是相对矫正图、y 轴向下的归一化 `CGRect`。

#### Scenario: Token coordinates are normalized and top-left based

- **WHEN** 为页面左上角附近的词产生词元
- **THEN** 该词元的 `boundingBox` 位于单位正方形内，x、y 接近 0，且 y 向下增长

### Requirement: Word-level boxes from per-range observation boxes

每个词的框 SHALL 通过 `VNRecognizedText.boundingBox(for:)` 对词的字符区间逐词切取，MUST NOT 直接使用整行框。

#### Scenario: Words on one line get distinct boxes

- **WHEN** 一行内包含多个词
- **THEN** 每个词都有独立且互不相同的 `boundingBox`

### Requirement: Basic text cleanup

管线 SHALL 对词元文本做基本清洗（去除首尾空白），且 SHALL 保持跨行断词原样记录、不做合并。

#### Scenario: Surrounding whitespace is trimmed

- **WHEN** 识别出的词带有首尾空白
- **THEN** 存下的词元文本不含首尾空白

#### Scenario: Hyphenated line break is preserved

- **WHEN** 一个词在换行处带连字符被拆开
- **THEN** 管线按原样分别记录，不把两段合并成一个词

### Requirement: Pure coordinate conversion functions

管线 SHALL 提供纯函数完成坐标换算（归一化转像素、Vision 坐标翻转到 UIKit 坐标），且这些函数 MUST 能脱离 Vision 与 UI 单独单测。

#### Scenario: Vision box flips into UIKit space

- **WHEN** 把一个 y 轴自下而上的 Vision 归一化框转换为 UIKit 坐标系
- **THEN** 结果框宽高不变，y 原点等于 1 减去原框下边缘
