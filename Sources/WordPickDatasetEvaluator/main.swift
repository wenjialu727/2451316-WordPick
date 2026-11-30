import Foundation
import WordPickCore
import WordPickVision

// 占位评估入口：本批仅验证可执行链路与包依赖可编译。
// TODO(C2): 读取固定样本数据集与 Ground Truth，输出词级 OCR 指标到 evaluation-report.json。
print("WordPickDatasetEvaluator: placeholder run (OCR evaluation lands in C2).")
print("WordPickVision pipeline: \(WordPickVision.pipelineVersion), placeholder=\(WordPickVision.isPlaceholder)")
print("WordPickCore smoke check: WordBand cases = \(WordBand.allCases.count), ReviewState cases = \(ReviewState.allCases.count)")
exit(0)
