# Proposal

## Why

C2 已完成「采集 → 矫正 → 词级 OCR → 词框回贴」，但结果页仍只显示统一蓝框，无法回答备考雅思 / 四六级用户最关心的“哪些词是我的生词”。C3 要在既有 `WordToken` 契约上补齐确定性的词形还原、词频分级与离线词典查询，让 F1 结果页能够标注 band、突出高亮生词候选并给出生词统计。

## What Changes

- 新增 `vocab-marking` 能力：消费 `word-ocr` 的 `[WordToken]`，逐词输出 `lemma`、复用 `data-model` 的 `WordBand` 以及 `isNewWord`；不在基础词表中的词均为生词候选，未知词默认高亮。
- 新增 `lemmatization` 能力：定义可替换的 `Lemmatizer` 协议与确定性规则实现，统一大小写和常见英文屈折形式；iOS 层可注入 NaturalLanguage `NLTagger` 实现，Core 与 SwiftPM 测试不依赖平台语言模型。
- 新增 `offline-dictionary` 能力：定义离线 `DictionaryService` 查询契约，返回音标、词性、中文释义与英文释义；词条只能由真实、公开、可核验的数据源导入，缺失字段留空，禁止补写或编造。
- 建立可复现的词表数据导入方案：从 ECDICT 或其可核验子集提取内置词表与词典子集，记录来源、许可、字段映射、输入校验和生成清单；随 App 发布的子集总量小于 20MB。
- 扩展 F1 结果页：`WordOverlayView` 按 band 着色并突出生词，新增带稳定 identifier 的“生词 N 个”统计；新增 UI 测试 T05，通过现有种子图入口断言统计出现，不对 OCR 精确文本或词框颜色做自动断言。

## Capabilities

### New Capabilities

- `vocab-marking`: 词元归一化后的分级与生词判定、逐词标注结果、结果页 band 着色及生词统计。
- `lemmatization`: 确定性的英文词形还原协议、规则实现、查表回退顺序与可替换的 `NLTagger` 精确实现。
- `offline-dictionary`: 可核验来源的离线词条子集、导入与打包约束，以及音标 / 词性 / 中英文释义的查询与缺失行为。

### Modified Capabilities

<!-- 无。既有 app-shell、data-model 与 word-ocr 的需求契约保持不变，C3 只复用其模型和输出。 -->

## Impact

- **Core**：后续在 `Sources/WordPickCore` 增加标注、词形还原与词典服务及对应资源加载；`Tests/WordPickCoreTests` 增加完全确定性的单元测试，不修改现有 `WordBand` 六值枚举。
- **数据与脚本**：后续新增可复现的词典 / 词表导入脚本、来源与许可记录、生成清单和小于 20MB 的精选子集；同一份资源由 SwiftPM 与 App target 引用，不复制数据、不引入第三方运行时依赖。
- **iOS / UI 测试**：后续调整 `HomeViewModel`、`AppDependencies`、`HomeView`、`WordOverlayView` 与 Xcode 资源引用，新增 T05；保留 T01–T04 和现有 `wordBox_N` 标识符。
- **边界**：本变更不实现 AI 讲解、生词点击详情、入本、复习或真实持久化；离线词典在 C3 仅作为可单测的本地服务，为 C4 离线兜底做准备。
