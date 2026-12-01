# Design

## Context

参见 `proposal.md` — Why。C2 已由 CI run 46547397577 验证六阶段全绿，结果页能稳定暴露 `wordBox_N`。当前 `WordToken` 位于 `Sources/WordPickVision`，而 `WordPickVision` 已依赖 `WordPickCore`；若 Core 的标注服务直接引用 Vision 会形成依赖环。App target 又采用直接编译同一份 Core / Vision 源码的方式，没有 Swift package 链接关系，因此资源加载不能只在 SwiftPM 路径上可用。

语言数据约束不变：词级、词形映射、音标、词性和释义必须可追溯到真实来源。规划阶段已核验 ECDICT 上游 README、文件元数据与 MIT LICENSE；完整 `ecdict.csv` 为 66,009,548 字节，不能直接作为 App 资源。本批只完成设计，不下载或生成数据。

## Goals / Non-Goals

**Goals:**

- 保持 OCR 输出契约不变，让 Core 能直接消费 `[WordToken]` 并输出逐词标注。
- 规则词形还原在 SwiftPM 测试中完全确定；iOS 可组合 NaturalLanguage 精确还原，但不能绕过来源验证。
- 同一份精选资源同时支持 SwiftPM 单测与 App，CI 不需要下载上游数据。
- 导入可复现、来源可审计、发布资源严格小于 20MB，UI 自动化不被 OCR 概率性结果绑死。

**Non-Goals:**

- 不根据用户个人掌握记录动态调整生词判定；C3 的“生词”是非基础词候选，用户反馈留待后续。
- 不从词频、拼写或模型记忆推断 CEFR / C2 等级，不补写来源缺失的释义。
- 不在本变更实现词典详情页、AI 讲解、入本或复习。
- 不调整 C2 的 OCR baseline 指标，不为 T05 增加精确识别文本或颜色断言。

## Decisions

### 1. `WordToken` 上移 Core，标注服务留在 Core

将 `Sources/WordPickVision/WordToken.swift` 原样移动到 `Sources/WordPickCore/WordToken.swift`，保持 `text`、归一化 `boundingBox`、初始化器和值语义不变；Vision 通过既有 Core 依赖继续暴露相同的 `[WordToken]` 输出，App 仍直接编译同一份源码。这样是模块归属调整，不改变 `word-ocr` 的行为契约。

新增不可变标注值（设计名 `MarkedWordToken`）保存原 token、`lemma`、`WordBand` 与 `isNewWord`。`VocabMarkingService` 只依赖 `Lemmatizer` 和已加载的 `VocabularyIndex`，不反向依赖 Vision、SwiftUI 或 `HomeViewModel`。OCR 与标注仍由 ViewModel 编排，View 只消费结果。

备选：让 Core 新增平行 token 类型再转换。排除，因为会复制 `WordToken` 契约并增加无意义的映射；让 Core 依赖 Vision 则会形成循环，亦排除。

### 2. 词形还原采用“来源映射 → 直接命中 → 平台结果 → 规则候选 → 原词”的固定顺序

定义同步 `Lemmatizer` 协议。所有实现先执行同一归一化：去首尾空白与约定的英文首尾句读、ASCII 小写化、保留内部连字符和撇号。之后按以下顺序取第一个已验证答案：

1. **来源变形映射**：优先使用 ECDICT `lemma.en.txt` 的明确变形 → lemma；所选词条的 `exchange` 中 `0:` 反向映射作为补充。这样即使 ECDICT 把 `played` 也列为独立词条，仍能归并为 `play`。
2. **直接命中**：没有指向其他原形的映射时，词形本身已在词典 / 词表中则保持不变，避免把 `red` 一类真实原形过度截断。
3. **可选平台实现**：iOS 的 `NLTaggerLemmatizer` 使用 NaturalLanguage 的 `.lemma` tag scheme、英语语言标记和单词区间；仅接受非空且能在内置词表或来源映射中验证的结果。
4. **Core 规则实现**：固定生成 `ies → y`、`es / s` 删除、`ed` 删除及补 `e`、`ing` 删除、去双写辅音及补 `e` 等候选；候选顺序写入测试，只有词表验证通过才可返回。
5. **保守回退**：全部失败则返回归一化原词，由标注层得到 `unknown`，不返回未经证实的词干。

Core 默认提供规则实现与来源映射，SwiftPM 单测不依赖 NLTagger 模型；App 在 `AppDependencies` 组合 NLTagger 适配器与规则回退，以满足课程点名的 NaturalLanguage 技术并改善不规则还原。这个取舍让同一领域契约在 SwiftPM 测试与 App 均可用，代价是不同 iOS 版本的 NLTagger 结果可能不同，因此 UI 测试不断言固定生词数。

### 3. 数据源使用已核验的 ECDICT 可达 raw URL，镜像必须证明同源

3c-1 实现时需要助手先在本机取得以下上游文件（本批未下载）：

| 用途 | URL | 规划阶段核验 |
|---|---|---|
| 完整字段来源，仅作本地导入输入，不入库 | `https://raw.githubusercontent.com/skywind3000/ECDICT/master/ecdict.csv` | 已核验存在，66,009,548 字节 |
| 明确变形 / lemma 映射，仅作本地导入输入，不入库 | `https://raw.githubusercontent.com/skywind3000/ECDICT/master/lemma.en.txt` | 已核验存在，2,318,694 字节 |
| 小型真实来源样本，用于审查导入字段与测试 fixture | `https://raw.githubusercontent.com/skywind3000/ECDICT/master/ecdict.mini.csv` | 已核验存在，4,204 字节 |
| 许可文本，随精选资源入库 | `https://raw.githubusercontent.com/skywind3000/ECDICT/master/LICENSE` | 已核验为 MIT License |

这些 URL 不经过本机被墙的 `https://github.com` 页面，属于优先采用的可达源。若本机 raw 也不可达，可使用**经核验指向同一上游内容和 commit 的 gitee 镜像**，或请用户提供上述四个文件；本设计不虚构一个未核验的 gitee 地址。通过 `https://api.github.com/repos/skywind3000/ECDICT/commits/master` 解析下载时的上游 commit，随后把输入 URL 固化到该 commit，并在清单记录上游与镜像 URL、commit、blob / 文件 SHA-256。

上游文件只进入本地导入工作目录，完整 CSV 与完整 lemma 文件不提交。CI 和单测只使用生成后已提交的子集，避免网络依赖与上游漂移。

### 4. 导入脚本用确定性规则生成 basic、band、lemma 与词典子集

新增设计中的 `scripts/vocab/import_ecdict.py`，仅使用 Python 标准库，在 Windows 接受本地 ECDICT 路径、来源 commit 与输出目录。脚本职责：

- 读取 ECDICT 已公开字段：`word`、`phonetic`、`definition`、`translation`、`pos`、`tag`、`frq`、`exchange`；按 UTF-8 CSV 解析，MUST NOT 以 Excel 另存导致编码变化。
- 统一按 ASCII 小写 lemma 建索引。发现同词同字段冲突，或准备发布的 band / C2 标记无法映射回来源行明确标签时，失败并列出原始行号，不由脚本猜测修正；`gre` / `toefl` 等本变更不采用的来源标签只记录忽略计数，不视为错误。
- **basic 口径**：从仅含英文字母、`frq > 0` 的唯一归一化词中，按 `frq` 升序、同频按词形字典序排序，取前 **2,800** 个。该数量位于要求的 2,500–3,000 范围，完全来自 ECDICT 当代语料库排序，不手写高频词清单。
- **考试 band**：只读取来源 `tag` 中明确的 `cet4` / `cet6` / `ielts` / `c2`；basic 优先，其余按 spec 的 `cet4 → cet6 → ielts → c2` 固定顺序。若所选上游没有 C2 标签，C2 集合允许为空，绝不能按稀有度补全。
- **发布选择**：词典条目覆盖 basic、四个考试集和固定 `dataset/ground-truth.json` 中可还原的词；未收录的 OCR 词仍可为 `unknown`。lemma 映射只保留与发布词集有关的记录，避免把完整 2.3MB 映射无选择地带入。
- **释义处理**：`translation` 与 `definition` 按来源换行拆成数组，去首尾空白、保持稳定去重；`pos` 原样映射为词性字符串，空字段保持空字符串 / 空数组，不做自动翻译。
- **确定输出**：所有集合排序、JSON 使用 UTF-8 与紧凑分隔符、对象键排序，不写当前时间。相同输入与参数重复执行必须得到相同 SHA-256；输出合计达到 20,000,000 字节即非零退出，不静默删减。

脚本输出 `basic.txt`、`bands.json`、`lemmas.json`、`dictionary.json`、`manifest.json` 与上游 `LICENSE-ECDICT`。清单记录每个输入的 URL / commit / SHA-256、每个非清单输出的 SHA-256、各集合计数、总字节数与许可文件位置，便于逐条审计。

备选：直接提交完整 CSV，排除，单文件已远超 20MB；用 AI 生成 2,800 高频词或补齐 C2，违反语言数据真实性，排除。

### 5. 资源放 SwiftPM resources，不放 `dataset/`；App 引用同一物理文件

结论：发布文件放在 `Sources/WordPickCore/Resources/Vocab/`，由 `Package.swift` 声明为 Core 的 `.process` resources；Xcode App 的 Resources phase 也引用这组同一路径文件，不复制到 `iOS/`。

- `dataset/` 专用于概率性 OCR 评估与 ground truth，不应成为运行时词典的隐式来源；放那里还需要测试依赖工作目录路径，App 也不会自动打包。
- SwiftPM resources 能让 `WordPickCoreTests` 通过 `Bundle.module` 稳定读取；App 组合根显式传入 `Bundle.main`，避免直接编译源码时没有 SwiftPM 生成的 `Bundle.module` accessor。
- 资源加载器接受显式 `Bundle`，Core 不写依赖当前工作目录的相对路径。CI Stage 2 验证 SwiftPM 资源，Stage 4 与 T05 验证 App Resources phase 是否漏配。

运行格式选紧凑 JSON + 文本，而非 SQLite：子集小于 20MB，Foundation 即可解析，导入结果容易 diff 和审计，无需新依赖。App 首次进入识别后在后台惰性加载并缓存不可变索引，避免启动时解析大 JSON；查询使用内存字典，标注在 ViewModel 的后台任务中完成后再发布到主 actor。

### 6. UI 用固定色板表达 band，用填充和线宽突出生词

`HomeViewModel` 在 OCR 成功后调用标注服务，发布同序标注与生词数；`HomeView` 增加 `newWordSummary`，`WordOverlayView` 改为消费标注但沿用同一坐标换算纯函数。

| band | 描边颜色 | 基础词 / 生词样式 |
|---|---|---|
| `basic` | 中性灰 | 1pt 描边，无填充 |
| `cet4` | 蓝 | 2.5pt 描边，同色 0.16 不透明度填充 |
| `cet6` | 绿 | 同上 |
| `ielts` | 橙 | 同上 |
| `c2` | 紫 | 同上 |
| `unknown` | 红 | 同上 |

保留 `wordBox_N` 与原词 label；不在 `WordOverlayView` 或其调用容器新增父级 accessibility identifier，避免重现 C2 的 identifier 传播覆盖。增加可访问性统计文本，但不把颜色当作唯一的信息载体，band 数据仍保留在标注模型中供后续详情与入本使用。

### 7. 自动测试只验证确定性，颜色由截图人工验收

- **词形还原单测**：大小写 / 句读、原形保护、明确不规则映射、`cities`、`boxes`、`played`、`running`、`making`、未知词回退，以及平台测试替身的空结果 / 未验证结果回退。
- **标注单测**：使用内存词表覆盖 basic 优先级、多考试标签固定优先级、六个 `WordBand`、`unknown` 默认生词、输入顺序与词框不变、空数组与统计数。
- **词典单测**：用 `ecdict.mini.csv` 来源行生成并人工核对的小 fixture，覆盖大小写查询、未命中、缺失字段、离线重复查询和真实资源加载；测试预期必须引用已审查来源行，不能由助手凭记忆填写。
- **导入验证**：在 Windows 实际运行脚本两次，保存计数、basic = 2,800、输入输出 SHA-256、总字节数与第二次逐字节一致的结果；本机不运行 Swift。
- **T05**：复用 `--uitest-seed-image` 绝对路径，先等待 `recognitionSummary`（最多 120 秒），再断言 `newWordSummary` 出现且 label 匹配“生词 非负整数 个”，附 `t05-vocab-marking` 截图；不断言精确 OCR 词序、固定 N 或颜色。T01–T04 原样回归。
- **人工验收**：从 `ui-screenshots` 核对六类色板中实际出现的类别、生词填充 / 加粗、基本词非高亮和词框对齐；无法由固定种子覆盖的 band 由确定性 UI preview / 测试 fixture 补图，不伪造真实词级数据。

## Risks / Trade-offs

- **ECDICT 的词频与考试标签不等同于个人掌握度** → C3 仅作为统一的生词候选基线，后续再由用户反馈修订；不得把 C2 或生词判定包装成个人能力测评。
- **上游 master 会变化** → 下载时解析并固定 commit，记录输入 SHA-256；以后升级数据必须显式修改清单并重新审查。
- **C2 来源可能为空或覆盖有限** → 允许空集并明确报告，不以词频推断；若后续引入独立 CEFR 数据源，需新增来源与许可审查。
- **规则仍可能漏还原或 NLTagger 随 OS 变化** → 来源映射优先、候选必须验证、未知词保守回退；核心规则单测保证底线，T05 不绑定固定 N。
- **SwiftPM / Xcode 双资源引用可能漏一端** → 共用同一物理文件，分别由 Stage 2 与 Stage 4 / T05 验证；不通过复制资源来消错。
- **JSON 全量载入有内存峰值** → 严格 20MB 上限、只保留必要字段、后台惰性加载一次并缓存；若超预算则导入失败并重新审查选择规则。

## Migration Plan

1. 先在 3c-1 固定来源并生成可审计资源，再移动 `WordToken` 和加入 Core 服务；现有 OCR 调用方与领域模型序列化不变。
2. 3c-2 才接入 App 资源、ViewModel 和 overlay，保留 T01–T04 作为回归门槛。
3. 本变更没有持久化数据或文件格式迁移；回滚时移除 C3 资源、服务接入和 UI 标注即可恢复 C2，不影响既有生词本数据。
