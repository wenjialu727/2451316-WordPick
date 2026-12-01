# demo-cache Specification

## Purpose
Defines the on-disk implementation of the explanation cache: what is persisted, when it is written, how lookups behave, how corrupted data is tolerated, and the constraint that pre-seeded cache entries must come from real online results.

## Requirements

### Requirement: Explanations survive app relaunch

讲解缓存 SHALL 提供磁盘实现，使同一句在应用重启后仍能命中此前缓存的在线讲解，无需重新请求网络。

#### Scenario: Cached explanation is returned after relaunch

- **WHEN** 一次在线讲解成功并写入缓存，随后应用重启并对同一句发起讲解
- **THEN** 直接返回缓存中的讲解，不发起网络请求

#### Scenario: Writing then reading in a new cache instance returns the same explanation

- **WHEN** 单元测试用一个实例写入后，用指向同一目录的新实例读取
- **THEN** 读到的讲解与写入内容等价

### Requirement: Only online results are cached

缓存 MUST NOT 存储离线降级结果；只有来源为在线模型的讲解才允许落盘。

#### Scenario: Offline fallback result is not persisted

- **WHEN** 讲解由离线降级产出并被要求写入缓存
- **THEN** 磁盘上没有新增条目，后续读取也得不到该条

#### Scenario: Online result is persisted

- **WHEN** 讲解由在线模型产出并被要求写入缓存
- **THEN** 磁盘上新增一个可被读取的条目

### Requirement: Cache writes are crash tolerant

缓存写入 SHALL 采用原子替换，MUST NOT 因写入中断留下半截文件；写入失败 MUST NOT 向调用方抛错，讲解能力不受缓存影响。

#### Scenario: Interrupted write does not corrupt existing entries

- **WHEN** 写入过程被中断
- **THEN** 已存在的条目仍可正常读取，缓存文件仍然可解析

#### Scenario: Missing cache directory is created on demand

- **WHEN** 首次写入时缓存目录不存在
- **THEN** 目录被创建并完成写入，不报错

### Requirement: Corrupted or incompatible cache degrades to empty

缓存文件缺失、内容损坏或版本不匹配时，读取 SHALL 视为空缓存；系统 MUST 在后续写入时用新内容覆盖，且 MUST NOT 因此阻断讲解。

#### Scenario: Corrupted file yields cache miss

- **WHEN** 缓存文件内容不是合法 JSON 时读取某句讲解
- **THEN** 返回未命中，讲解流程正常继续走在线或离线路径

#### Scenario: Version mismatch yields cache miss

- **WHEN** 缓存文件的版本字段与当前实现不匹配时读取
- **THEN** 返回未命中，不抛错

### Requirement: Seeded cache entries come from real online results

任何随包分发的预置缓存 MUST 来自真实在线调用结果，并记录抓取日期与供应商标识；MUST NOT 手写或编造讲解内容作为预置缓存。

#### Scenario: Seeded entries carry provenance

- **WHEN** 检查预置缓存文件
- **THEN** 每个条目都带有抓取日期与供应商标识

#### Scenario: No seeding when no real capture is available

- **WHEN** 没有可用的真实在线抓取结果
- **THEN** 不提供预置缓存，演示走离线降级路径
