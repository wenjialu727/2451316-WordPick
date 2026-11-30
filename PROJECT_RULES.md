# PROJECT_RULES.md

WordPick（拾词）项目的强制工程规则。所有批次执行均须遵守，违反即视为不合格。

1. **业务逻辑不进 View；ViewModel 用 `@MainActor` + `ObservableObject`。**
   SwiftUI `View` 只负责声明式渲染与用户事件转发；状态持有、领域规则、仓库调用全部放在 `@MainActor` 标注的 `ObservableObject` ViewModel 中。View 不得直接访问 `WordBookRepository` 或计算复习调度。

2. **App Target 与 `Package.swift` 共用同一份 `Sources/WordPickCore`。**
   领域模型、仓库、调度器只存在一份源码，位于 `Sources/WordPickCore/`。iOS App target 通过引用同一路径编译，禁止复制出第二份核心源码，避免实现漂移。

3. **禁止一次性生成整个 App，按 SDD（Spec-Driven Development）拆分。**
   每个能力先写 OpenSpec proposal/design/specs，再实现，再测试，再提交。不允许跳过规范直接产出大段 App 代码，也不允许单批跨越多个未规划的能力。

4. **AI 生成代码须经测试与人工验证。**
   AI 产出的任何源码都必须配套可执行的单元测试或 UI 测试，并由人工核对逻辑与命名后才能合入。"看起来能跑"不算通过。

5. **语言数据（词义 / 例句 / 词频分级）不得编造。**
   词条的释义、例句、词级标注必须来自可信词典或固定样本数据集；未知时显式标记 `unknown` / 留空，绝不杜撰释义或例句。

6. **OCR 等概率性功能用固定数据集 + Ground Truth 评估。**
   概率性功能（词级 OCR 准确率、框选召回等）不写"断言确切识别结果"的单元测试，改为用固定样本数据集与人工标注 Ground Truth 跑 `WordPickDatasetEvaluator` 评估，指标写入评估报告。
