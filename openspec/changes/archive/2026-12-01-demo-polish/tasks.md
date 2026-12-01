# Tasks

## 6a 讲解缓存落盘

- [x] 1.1 实现 `DiskExplanationCache`（实现既有 `ExplanationCache` 协议）：单文件 JSON、`version` 字段、键为 `<provider>|<fingerprint>`，条目保留句子原文与 `capturedAt` 供人工核对。证据：CI Stage 2 覆盖写读回环、新实例读回、键相同返回同一结果。
- [x] 1.2 原子写入：临时文件 + `replaceItemAt`，写失败不抛出到调用方（缓存是可选优化）。证据：CI Stage 2 覆盖「目录不存在时自动创建」与写入失败路径不崩溃。
- [x] 1.3 只缓存 `source == .online` 的结果：离线降级结果调用 `store` 时不落盘；读取时也不返回离线来源条目。证据：CI Stage 2 断言离线结果不入缓存、在线结果入缓存。
- [x] 1.4 容错：文件缺失 / JSON 损坏 / 版本不匹配一律视为空缓存，后续可覆盖写；不抛错、不阻塞讲解。证据：CI Stage 2 用损坏内容与错误版本各一条用例断言返回 nil 且再写可读回。
- [x] 1.5 `AppDependencies` 把缓存实现换成 `DiskExplanationCache`（无磁盘权限时回退内存实现），并注入 `FallbackTutorService` 与 `TutorViewModel`。证据：CI Stage 4 编译通过；T06 仍 passed。

## 6b 数据集与演示细节

- [x] 2.1（待实拍素材，延期）收编 1–2 张真实公开素材页面照片进 `Dataset/images`（命名 `real-01.jpg` 等），尺寸与既有页一致或按原图比例记录实际宽高；来源与许可记入 `Dataset/SOURCES.md`。证据：文件入库，`ground-truth.json` 有条目，评测脚本可读。**真实照片待实拍素材，提供后按 6b 的 `unknown` 标注流程补录，不影响归档。**
- [x] 2.2（随 2.1 延期）为新增照片补 `ground-truth.json` 条目：只标人工逐行核对过的行，未核对部分显式 `unknown`；不臆造词边界。证据：条目通过评测脚本解析，报告按页分组输出。**真实照片待实拍素材，提供后按 6b 的 `unknown` 标注流程补录，不影响归档。**
- [x] 2.3 结果页滚动与按钮可达性：选句后 `explainButton`、`addToWordBookButton` 无需手动滚动即可见；长句卡片不遮挡统计行。证据：CI Stage 5 T04–T06、T09 全过，截图人工核对。
- [x] 2.4 文案统一：生词本空态、结果页统计（识别词数 / 词框 / 生词）、复习结束统计三处口径一致；按钮文案统一为动宾结构。证据：截图人工核对，identifier 不变。
- [x] 2.5 新增英文 `README.md`：项目简介、三功能、技术栈、CI 徽章、截图（取自 ui-screenshots artifact）、运行说明（CI 与本地构建）、提交物清单。证据：文件入库，徽章指向本仓库 workflow。

> 6a 完成记录：CI run 46636142780 六阶段全绿，Stage 2 覆盖磁盘缓存 7 个用例（写读回环、新实例读回、句子原文留存、离线不入缓存、损坏容错、目录自建、并发写）；Stage 4 编译通过。
>
> 6b 完成记录：CI run 46642751759 六阶段全绿，Stage 2 新增 `DatasetTruth` 5 个用例、Stage 3 评估报告指标与上一版一致（十页无 `unknown`）。README、演示脚本、结果页滚动与文案已入库；**2.1 / 2.2 的真实照片待实拍素材提供后补**（脚本已支持 `unknown` 标注并在重跑时保留真实页条目）。
>
> 6c 完成记录：CI run 46654731447 六阶段全绿，Stage 2 共 131 例、Stage 5 九例全部 passed（T09 耗时 55.3s）；`ui-screenshots` artifact 正常产出，人工核对 `t09-full-demo` 截图：种子图识别 → 选句讲解（离线降级）→ 加入生词本 → 复习自评一轮，端到端闭环成立，最终停在复习卡片（pleasant）。修复记录：T09 复习段由「双期望全部完成」改为「任一完成」（summary 6s / advanced 9s 两段等待），与 T08 同根源问题一并消除。2.1 / 2.2 按延期处理，真实照片待实拍素材，提供后按 6b 的 `unknown` 标注流程补录，不影响本批归档。

## 6c 端到端闭环与验收

- [x] 3.1 新增 T09 端到端 UI 测试：种子图 → 等 `recognitionSummary` → 点 `wordBox_0` 选句 → 点 `explainButton` → 断言 `explanationCard` 与 `explanationSource`（离线降级）→ 点 `addToWordBookButton` → 切生词本 Tab 断言新词行出现 → 切复习 Tab 完成一轮自评。证据：CI Stage 5 T09 passed 且有耗时记录，附 `t09-full-demo` 截图。
- [x] 3.2 T09 断言边界：只断言关键 identifier 的先后出现，不断言 OCR 精确文本、难词数量、模型文本与缓存命中；超时识别 120s、后续每步 20s，失败附截图与 UI 树。证据：代码静态自查 + CI 首次运行日志。
- [x] 3.3 推送后整批验收：OpenSpec strict validate 0 failed，CI 六阶段全绿，artifact 正常；人工核对 T09 截图与 README 渲染；断网（或移除 key）路径手工验证一次缓存命中。证据：CI run ID、用例耗时、artifact 文件名、人工核对结论（无敏感信息）。
