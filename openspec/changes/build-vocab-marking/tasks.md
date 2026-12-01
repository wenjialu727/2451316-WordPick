# Tasks

## 3c-1 Core 服务、可核验数据与确定性单测

- [x] 1.1 按 `design.md` 决策 3 的四个 raw URL 获取 ECDICT `ecdict.csv`、`lemma.en.txt`、`ecdict.mini.csv` 与 `LICENSE`，解析并固定上游 commit，计算输入 SHA-256；完整大文件放被忽略的本地导入目录，不提交。证据：下载与校验命令输出包含四个 URL、commit、字节数和 SHA-256，`git status` 不含完整上游文件。完成：上游 commit `39cfb9672c0906b63569e0453c2e6abfb9ab182a`，四文件均已从该 commit 的 raw URL 下载并校验，`.import/` 经 `git check-ignore` 确认忽略
- [x] 1.2 实现 `scripts/vocab/import_ecdict.py`（Python 标准库）与导入器测试，覆盖字段映射、basic 前 2,800 的确定性排序、固定 band 优先级、显式 C2 校验、缺失字段留空、重复冲突报错和 20,000,000 字节超限失败。证据：Windows 上 `python -m unittest discover -s scripts/vocab -p "test_*.py"` 全部通过，并保留测试输出。完成：12 个测试通过（Ran 12 tests，OK），含 CLI 超限非零退出、不留下 manifest，以及 `a` / `a.` 来源缩写不冲突回归
- [x] 1.3 用同一输入连续运行导入器两次，生成 `basic.txt`、`bands.json`、`lemmas.json`、`dictionary.json`、`manifest.json`、`LICENSE-ECDICT`；确认 basic = 2,800、所有发布资源合计 < 20,000,000 字节、第二次输出哈希逐项一致、C2 无来源时为空而非推断。证据：两次命令输出、最终计数 / 字节数 / SHA-256 对照和 manifest 内容，完整 `ecdict.csv` / `lemma.en.txt` 未入库。完成：basic 2,800、dictionary 8,450、lemmas 13,400、C2 = 0，总字节 4,249,125；两次六个文件 `all_byte_identical=True`
- [x] 1.4 将生成子集放到 `Sources/WordPickCore/Resources/Vocab/`，在 `Package.swift` 声明 Core resources，并加入基于真实 `ecdict.mini.csv` 来源行且经人工核对的词典 fixture；禁止手填无来源词义。证据：资源文件与 manifest 可审查，fixture 注释指向对应上游文件和来源行，精确 `git diff --stat` 不含完整上游数据。完成：Core 与测试 target 均声明 resources；fixture 三词条逐字段对应 mini CSV 第 26 / 27 / 28 行，发布资源哈希与 run1 相同
- [ ] 1.5 把 `WordToken.swift` 从 Vision 原样移动到 Core，更新必要的模块导入与 Xcode 文件引用，保持 `text` / `boundingBox` / 初始化器不变且全仓仅一份 `WordToken`。证据：`grep` 仅一处类型定义、移动 diff 无字段变化，最终 CI Stage 1 / 4 编译通过。实现完成：移动前后逐字节一致，pbxproj 与 Evaluator / Vision 引用已更新；CI Stage 1 / 4 待推送验收
- [ ] 1.6 实现同步 `Lemmatizer` 协议、Core 规则实现、来源映射优先与可注入平台回退；新增确定性单测覆盖归一化、原形保护、不规则映射、`cities` / `boxes` / `played` / `running` / `making`、未知原词回退、空平台结果与未验证平台结果。证据：CI Stage 2 对应测试全部 passed，测试输出列出上述用例。实现完成：新增 14 个确定性测试并固定候选顺序；CI Stage 2 待推送验收
- [ ] 1.7 实现 `DictionaryService`、离线词条模型与显式 `Bundle` 资源加载，查询不发起网络；单测覆盖真实资源加载、ASCII 大小写、未收录返回空、缺失字段为空、来源释义顺序 / 去重和重复查询一致。证据：CI Stage 2 词典测试 passed，测试预期与已审查 ECDICT 来源行一致。实现完成：新增 6 个测试，Core 源码无网络 API；CI Stage 2 待推送验收
- [ ] 1.8 实现 `VocabularyIndex` 与 `VocabMarkingService`，复用既有六值 `WordBand`；单测覆盖 basic 优先、`cet4 → cet6 → ielts → c2` 优先级、所有词表未命中为 `unknown`、非 basic 均为生词、token 顺序 / 文本 / 词框不变、空数组和生词统计。证据：CI Stage 2 标注测试 passed，现有 Core / Vision 单测无回归。实现完成：新增 6 个测试；CI Stage 2 与既有测试回归待推送验收
- [ ] 1.9 完成 3c-1 静态自查并推送验证：本机只运行导入器测试与 `npx --no-install openspec validate --all --strict`，不运行 Swift；确认 OpenSpec 0 failed，CI Stage 1 / 2 全绿。证据：本地 validate 输出与 CI run ID / 链接，报告中列出新增测试数和实际资源体积。本地完成：OpenSpec 9 passed / 0 failed，导入器 12 tests OK，新增 Swift 测试 26 个，资源 4,249,125 字节；按本批约束未推送，CI run ID 待补

## 3c-2 iOS 注入、结果页高亮与 T05

- [ ] 2.1 在 iOS 层实现 NaturalLanguage `.lemma` 的 `NLTaggerLemmatizer` 适配器，并由 `AppDependencies` 组合“来源映射 → 直接命中 → NLTagger → 规则回退”；使用 `Bundle.main` 加载同一份 Core 资源，后台惰性缓存不可变服务。证据：CI Stage 4 编译通过，组合根无第二份数据文件，T05 能完成真实资源加载
- [ ] 2.2 更新 `HomeViewModel`，在 OCR 成功后于后台任务执行逐词标注，再向主 actor 发布同序标注和生词数；View 不直接访问词典或计算 band。证据：CI Stage 4 通过，静态自查 View 无词典 / 词表计算，Core 标注单测仍全绿
- [ ] 2.3 更新 `WordOverlayView` 按 design 色板绘制 basic / cet4 / cet6 / ielts / c2 / unknown，非 basic 使用 2.5pt 描边与 0.16 填充，保持原坐标映射、`wordBox_N` 和原词 label，且不给父容器新增 accessibility identifier。证据：CI T04 仍 passed，`grep` 确认子词框 identifier 未改且调用链无 `wordOverlay` 父 identifier，截图可供人工核对
- [ ] 2.4 在 `HomeView` 结果页增加“生词 N 个”统计，identifier 为 `newWordSummary`，N 直接来自当前标注中的 `isNewWord` 数量。证据：Core 统计单测与 UI T05 passed，结果页可见文本符合固定格式
- [ ] 2.5 新增 UI 测试 T05：复用 `page-01.png` 绝对路径注入，先等 `recognitionSummary` 最多 120 秒，再断言 `newWordSummary` 出现并匹配“生词 非负整数 个”，附 `t05-vocab-marking` 截图与失败 UI 树；不断言精确 OCR 文本、固定 N 或颜色，T01–T04 不改断言语义。证据：CI Stage 5 显示 T01–T05 全部 passed，T05 有耗时记录，失败诊断代码可审查
- [ ] 2.6 推送后完成整批验收：OpenSpec strict validate 0 failed，CI 六阶段全绿，`evaluation-report` 与 `ui-screenshots` artifact 正常；人工打开 T05 截图核对实际出现的 band 颜色、生词填充 / 加粗、基础词非高亮、词框对齐与统计文本。证据：CI run ID / 链接、T05 耗时、artifact 文件名、人工核对结论，以及 manifest 中最终来源 commit / 计数 / SHA-256 / 总字节数
