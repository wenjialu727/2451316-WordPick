# shake-to-review Specification

## Purpose
Defines the shake-to-review trigger: the deterministic threshold and debounce rule, the degraded entry point when motion data is unavailable, and the fact that automated tests only cover the state machine.

## Requirements

### Requirement: Shake is detected by threshold plus debounce

摇一摇判定 SHALL 基于加速度合向量模长与固定阈值比较，并在触发后进入去抖窗口；窗口内的后续超阈样本 MUST NOT 重复触发。

#### Scenario: Sub-threshold motion does not trigger

- **WHEN** 加速度模长低于阈值
- **THEN** 不触发复习

#### Scenario: Threshold crossing triggers once

- **WHEN** 加速度模长超过阈值且不在去抖窗口内
- **THEN** 触发一次复习

#### Scenario: Debounce suppresses repeats

- **WHEN** 去抖窗口内再次出现超阈样本
- **THEN** 不重复触发

### Requirement: Shake entry degrades gracefully without motion hardware

当设备不提供加速度计时，界面 SHALL 隐藏摇动提示并 MUST 提供等效的按钮入口；两条路径 MUST 进入同一个随机复习流程。

#### Scenario: Simulator hides the shake hint

- **WHEN** 应用运行在不支持加速度计的环境
- **THEN** 不显示摇动提示，而显示按钮入口

#### Scenario: Button entry starts the same flow

- **WHEN** 用户点击按钮入口
- **THEN** 进入与摇一摇完全相同的随机复习流程

### Requirement: Shake starts a single random review session

摇一摇 SHALL 以生词本中的随机条目开始一次复习；会话进行中 MUST NOT 因再次摇动而重入或重置当前会话。

#### Scenario: Shake starts a session with one entry

- **WHEN** 在无进行中会话时摇动设备
- **THEN** 以一条随机条目开始复习会话

#### Scenario: Shake during a session is ignored

- **WHEN** 复习会话正在进行时再次摇动
- **THEN** 当前会话保持不变

### Requirement: Automated tests cover the state machine only

摇一摇的自动化测试 SHALL 只覆盖判定状态机与按钮入口流程，MUST NOT 依赖真实传感器数据或设备摇动。

#### Scenario: Unit tests feed synthetic samples

- **WHEN** 运行摇一摇相关单元测试
- **THEN** 测试以构造的加速度样本驱动状态机，不需要真机传感器

#### Scenario: UI test uses the button entry

- **WHEN** UI 测试在模拟器中验证摇一摇链路
- **THEN** 通过按钮入口进入复习，不模拟摇动事件
