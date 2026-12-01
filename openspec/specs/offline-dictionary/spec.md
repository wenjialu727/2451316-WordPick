# offline-dictionary Specification

## Purpose
Defines the bundled offline dictionary query contract and the provenance, deterministic import, missing-data behavior, network independence, and size limits required for a verifiable ECDICT-derived subset.

## Requirements

### Requirement: Dictionary lookup returns a complete entry shape

`DictionaryService` SHALL 按归一化 lemma 提供不区分 ASCII 大小写的精确查询，并在命中时返回包含 `lemma`、`phonetic`、`partOfSpeech`、`chineseMeanings` 与 `englishMeanings` 的词条；中文与英文释义 SHALL 分别保留来源中的分行顺序并去除重复项。

#### Scenario: Existing lemma returns source-backed fields

- **WHEN** 查询一个已随子集发布的 lemma
- **THEN** 返回该 lemma 的音标、词性、中文释义数组与英文释义数组，内容与来源字段映射一致

#### Scenario: Lookup ignores ASCII letter case

- **WHEN** 同一 lemma 分别以全小写和首字母大写查询
- **THEN** 两次返回相同词条

### Requirement: Missing entries and fields remain explicitly empty

查询未收录 lemma 时，`DictionaryService` SHALL 返回空结果；词条缺少音标、词性或任一语种释义时 SHALL 分别返回空字符串或空数组，MUST NOT 用其他词的字段、模型记忆或自动翻译补齐。

#### Scenario: Unlisted lemma has no fabricated entry

- **WHEN** 查询不在内置子集中的 lemma
- **THEN** 查询返回空结果，不生成临时词条

#### Scenario: Missing translation stays empty

- **WHEN** 来源词条没有中文释义但有英文释义
- **THEN** 返回词条的中文释义数组为空，英文释义仍按来源返回

### Requirement: Queries work entirely offline

词条加载与查询 MUST NOT 发起网络请求；对同一份内置数据与同一查询词，结果 SHALL 确定且可重复。

#### Scenario: Airplane-equivalent environment still answers a bundled lookup

- **WHEN** 运行环境没有任何可用网络连接
- **THEN** 已收录 lemma 的查询仍返回同一份本地词条

### Requirement: Every bundled record has verifiable provenance

内置词条、基础词表、考试 band 与变形映射 SHALL 来自真实、公开、可核验的数据源；发布数据 SHALL 附带来源 URL、上游版本或 commit、输入与各非清单输出文件的 SHA-256、许可文本及条目计数，MUST NOT 收录无法追溯到来源行的 AI 生成语言数据。

#### Scenario: Manifest accounts for every generated resource

- **WHEN** 审查随 App 发布的词典与词表资源
- **THEN** 清单列出来源与校验信息，且生成资源中的每个条目都可由导入脚本映射回来源记录

#### Scenario: Unknown source band is not silently accepted

- **WHEN** 导入记录包含来源未明确支持的考试 band 或 C2 标记
- **THEN** 导入失败并报告该记录，不把它写入发布资源

### Requirement: Import is deterministic and reproducible on Windows

导入工具 SHALL 使用可在 Windows 运行的脚本和固定字段映射，从同一份输入生成分字节一致的输出；词条与词表 SHALL 使用明确排序，CI 与 SwiftPM 测试 SHALL 只读取已提交的子集，不在测试时下载完整词典。

#### Scenario: Repeated import produces identical artifacts

- **WHEN** 使用相同输入文件、参数与脚本连续执行两次导入
- **THEN** 两次生成的发布资源 SHA-256 完全相同

#### Scenario: Tests do not depend on upstream availability

- **WHEN** CI 在无法访问数据源主机的情况下执行单元测试
- **THEN** 词典与标注测试仍能读取已提交子集并正常完成

### Requirement: Bundled subset stays below the size budget

随 SwiftPM 与 App 发布的词典、词表和变形映射资源合计 SHALL 小于 20,000,000 字节；完整上游词典 MUST NOT 原样打入 App，超出预算时导入 SHALL 失败并报告实际字节数，MUST NOT 静默截断词条或释义。

#### Scenario: Generated resources satisfy the budget

- **WHEN** 导入工具完成一次发布构建
- **THEN** 清单记录合计字节数，且该值小于 20,000,000

#### Scenario: Oversized output fails loudly

- **WHEN** 一次导入产生的资源合计达到或超过 20,000,000 字节
- **THEN** 工具以非零状态结束并报告体积，不留下可被误认为完整有效的发布清单
