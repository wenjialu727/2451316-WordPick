# ocr-evaluation Specification

## Purpose
Defines the dataset-driven evaluation of the OCR pipeline: word-level precision, recall and F1 plus line-level character error rate, written to a report with a human-readable summary.

## Requirements

### Requirement: Dataset-driven evaluation

`WordPickDatasetEvaluator` SHALL 读取 `dataset/images/*.png` 与 `dataset/ground-truth.json`，对每张图执行 document-crop 与 word-ocr，并与真值比对评估。

#### Scenario: All images are evaluated

- **WHEN** 评估器针对样本数据集运行
- **THEN** 每一张有真值的图片都被处理并计入报告

### Requirement: Word-level precision, recall and F1

评估器 SHALL 计算词级 precision、recall 与 F1：预测框与真值框 IoU ≥ 0.5 且文本等价时记为命中。

#### Scenario: Matching requires both geometry and text

- **WHEN** 预测框与真值框 IoU ≥ 0.5，但文本不等价
- **THEN** 该预测不计为命中

#### Scenario: Matching prediction counts as hit

- **WHEN** 预测框与真值框 IoU ≥ 0.5 且文本等价
- **THEN** 该预测计为一次命中并参与 P/R/F1 计算

### Requirement: Line-level character error rate

评估器 SHALL 计算行级字符错误率（CER）。

#### Scenario: CER is reported

- **WHEN** 评估完成
- **THEN** 报告中包含由数据集计算出的行级 CER

### Requirement: Report file and human-readable summary

评估器 SHALL 把结果写入 `evaluation-report.json`，并 SHALL 在标准输出打印人类可读摘要。

#### Scenario: Report file is produced

- **WHEN** 评估器处理完数据集
- **THEN** `evaluation-report.json` 存在，且包含逐图指标与汇总指标

### Requirement: Baseline without hard threshold

首次评估 SHALL 只记录 baseline，MUST NOT 设置准确率硬门槛，但报告 MUST 完整。

#### Scenario: Low accuracy still exits successfully

- **WHEN** 评估完成且指标低于未来目标值
- **THEN** 评估器仍以退出码 0 结束

### Requirement: Exit code reflects processing success

当数据集中每一项都处理成功时，评估器 SHALL 以退出码 0 结束。

#### Scenario: Successful run exits zero

- **WHEN** 所有图片与真值均无错误地完成处理
- **THEN** 进程退出码为 0
