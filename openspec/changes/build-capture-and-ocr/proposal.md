# Proposal

## Why

批次 2 交付了可运行骨架，但 F1「拍文取词」仍停在占位：拾词 Tab 只有两个假按钮，`WordPickVision` 只有一个 Stub，`WordPickDatasetEvaluator` 只打印一行占位，仓库也没有任何样本数据。C2 要把「采集 → 文档矫正 → 词级 OCR → 量化评估」这条链路做成真实、可单测、可在 CI 上产出报告的实现，为 C3 的词表标注与生词高亮提供稳定输入。

## What Changes

- **WordPickVision 从占位变成真实管线**：落地 `document-crop`（Vision 文档分割 + Core Image 透视矫正）与 `word-ocr`（`VNRecognizeTextRequest` 词级识别 + 纯函数坐标换算），并为 `capture` 提供平台无关的图像方向归一化工具。
- **WordPickDatasetEvaluator 从打印占位变成真实评估**：读取 `dataset/images/*.png` 与 `dataset/ground-truth.json`，逐图跑完整管线，计算词级 precision / recall / F1 与行级 CER，写入 `evaluation-report.json` 并打印人类可读摘要。
- **CI Stage 3 从占位运行变成真实评估**，并上传评估报告 artifact；首次运行只记录 baseline，不设硬性准确率门槛。
- **新增 `dataset/` 样本数据**：8–12 张合成渲染的雅思风格英文阅读页 PNG，以及由渲染脚本在布局时直接记录的 `ground-truth.json`；生成脚本为 Python（Pillow），本机 Windows 可运行，脚本与数据一并入库（PNG 体积小，不用 LFS）。
- **iOS 拾词 Tab 从占位按钮变成真实采集流程**：`AVCaptureSession` 拍照单帧、`PhotosPicker` 相册选图、`--uitest-seed-image <resourceName>` 调试注入，识别完成后在页面上展示词框 overlay。

## Capabilities

### New Capabilities

- `capture`: 两条采集入口（相机单帧 / 相册选图）、方向归一为 `.up` 的 `CGImage`、相机不可用时的降级提示与相册兜底、UI 测试的确定性样本注入。
- `document-crop`: Vision 文档四边形检测与 `CIPerspectiveCorrection` 透视矫正，检测失败时原图直通并标记 `cropped = false`，管线跨 iOS / macOS。
- `word-ocr`: 词级识别输出 `[WordToken]`（相对矫正图、y 轴向下的归一化框）、逐词切框、基本文本清洗、可脱离 Vision 单测的坐标换算纯函数。
- `ocr-evaluation`: 数据集评估器读取样本与真值，计算词级 P/R/F1（IoU ≥ 0.5 且文本等价记为命中）与行级 CER，产出报告并打印摘要。
- `sample-dataset`: 合成渲染阅读页数据集，ground truth 由渲染器在布局时直接记录，生成脚本为 Python（Pillow）并随数据入库。

### Modified Capabilities

- `app-shell`: 拾词 Tab 的采集入口由"占位提示"改为真实采集流程，「WordPick tab exposes two capture entry points」需求随之修订。

## Impact

- **代码**：`Sources/WordPickVision`（Stub 扩为真实管线）、`Sources/WordPickDatasetEvaluator`（占位改真实评估）、`Sources/WordPickCore`（新增平台无关的坐标换算值类型与纯函数，不改既有领域模型契约）、`iOS/`（采集 UI、调试注入、词框 overlay）、`UITests/`（新增 T04）、`.github/workflows/ci.yml`（Stage 3 改为评估并上传报告 artifact）。
- **数据与脚本**：新增 `dataset/images/*.png`、`dataset/ground-truth.json`、`scripts/dataset/generate_dataset.py`（`scripts/trae/` 仍在 ignore 中，`scripts/dataset/` 正常入库）。
- **依赖与版权**：不引入第三方运行时依赖；数据集使用自拟英文文本合成，无版权风险。
- **本批不涉及**：词表分级标注与生词高亮（C3）、AI 讲解（C4）、复习闭环（C5）、真实外刊照片的人工标注。
