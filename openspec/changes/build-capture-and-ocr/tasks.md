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

- [ ] 2.1 实现相机采集（`AVCaptureSession` 单帧）与相册选图（`PhotosPicker`），采集结果归一为 `.up` 的 `CGImage`；验证模拟器下相机不可用时显示降级提示且相册入口可用
- [ ] 2.2 实现 `--uitest-seed-image <resourceName>` 调试注入（从 UITests bundle 资源载入并直接进入识别）；验证带该参数启动可跳过相机/相册 UI，资源缺失时进入错误状态
- [ ] 2.3 实现识别结果页面与词框 overlay（按 `WordToken.boundingBox` 绘制到矫正图上）；验证模拟器手动走一遍相册路径可看到词框
- [ ] 2.4 新增 UI 测试 T04：以 `--uitest-seed-image` 注入样本图，断言词框 overlay 出现；验证 CI 模拟器 UI 测试全绿
- [ ] 2.5 更新拾词 Tab 的 View/ViewModel 与既有 T03（入口按钮仍存在），保持三 Tab 结构与生词本、复习行为不变；验证 T01–T04 全部通过
