# Tasks

## 3b-1 WordPickVision 管线、样本数据集与评估

- [x] 1.1 实现 `Sources/WordPickVision` 的 document-crop：`VNDetectDocumentSegmentationRequest` 检测 + `CIPerspectiveCorrection` 矫正，返回 `CGImage` 与 `cropped`；无有效四边形时原图直通 `cropped = false`；双平台编译由 CI `swift build` 验证
- [x] 1.2 实现 word-ocr：`VNRecognizeTextRequest`（accurate、英语为主）+ 逐词 `boundingBox(for:)` 切框 + 首尾空白清洗；输出 `[WordToken { text, boundingBox }]`（归一化、y 向下）
- [x] 1.3 实现坐标换算纯函数（归一化→像素、Vision→左上原点 y 翻转）；`Tests/WordPickVisionTests` 覆盖 5 个用例（左上、贴顶、四舍五入、整图、零尺寸），由 CI `swift test` 执行
- [x] 1.4 编写 `scripts/dataset/generate_dataset.py`（Pillow，自拟英文文本），已在本机 Windows 运行生成 10 张阅读页 PNG 与 `dataset/ground-truth.json`（1200 词）
- [x] 1.5 实现 `WordPickDatasetEvaluator` 真实评估：读取 `dataset/`，逐图跑 crop + ocr，计算词级 P/R/F1（IoU ≥ 0.5 且文本等价）与行级 CER，写 `evaluation-report.json` 并打印摘要
- [x] 1.6 更新 CI Stage 3 为真实评估，并新增 `evaluation-report.json` 的 artifact 上传（Stage 3b，缺失即失败）
- [x] 1.7 首次运行记录 baseline 指标：报告写入 `baseline = true` 且不设门槛，包含逐图与汇总指标；数值由 CI run 46411744664 证实
- [x] 1.8 推送后确认 Stage 3 通过、`evaluation-report` artifact 可下载，首次 baseline 已记录（CI run 46411744664：词级 P/R/F1 = 0.6908（829/1200），CER = 0，cropSuccessRate = 1.0）

## 3b-2 iOS 采集 UI 与词框 overlay

- [x] 2.1 实现相机采集（`AVCaptureSession` 单帧）与相册选图（`PhotosPicker`），采集结果经 `ImageNormalizer` 归一为 `.up` 的 `CGImage`；模拟器/无相机/权限拒绝时显示降级提示且相册入口可用
- [x] 2.2 实现 `--uitest-seed-image <绝对路径>` 调试注入（UITests 用 `Bundle(for:)` 取样本图绝对路径传入），按路径加载并直接进入识别；找不到时进入失败状态
- [x] 2.3 实现识别结果页与词框 overlay：`CoordinateConversion.aspectFitRect` / `mapNormalizedBox` 纯函数做显示缩放映射（含 4 个单测），每个 `WordToken` 一个描边矩形，identifier 为 `wordBox_N`
- [x] 2.4 新增 UI 测试 T04：注入样本图后断言 `wordBox_0`、`wordBox_1` 出现；T01–T03 与截图用例保持不变
- [x] 2.5 App target 直接编译同一份 `Sources/WordPickVision` 4 个文件（不复制、不引入 package 依赖），pbxproj 引用逐条核对；拾词 Tab 状态机 idle/capturing/cropping/recognizing/done/failed 落在 ViewModel
- [x] 2.6 推送后确认 CI 六阶段全绿（含 T01–T04 与 ui-screenshots artifact）；证据：CI run 46547397577（2026-12-01）六阶段全绿，T04 passed（17.65s），`wordBox_0` / `wordBox_1` 断言通过，ui-screenshots artifact 正常
