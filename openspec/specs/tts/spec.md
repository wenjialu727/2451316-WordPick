# tts Specification

## Purpose
Defines pronunciation playback for word book entries and review cards: where playback is triggered, which language is used, and the explicit exclusion of audio assertions and speech scoring.

## Requirements

### Requirement: Pronunciation is available from word book rows and review cards

生词本条目与复习卡片 SHALL 提供发音入口，点击后以英语语音朗读当前词形；同一时刻 MUST 只有一个朗读在进行。

#### Scenario: Tapping the speaker reads the word

- **WHEN** 用户点击某条目的发音入口
- **THEN** 以英语朗读该词形

#### Scenario: New playback replaces the previous one

- **WHEN** 朗读进行中点击另一个词的发音入口
- **THEN** 先停止当前朗读再开始新的朗读

### Requirement: Playback is isolated behind a service protocol

发音能力 SHALL 通过服务协议暴露给界面，UI MUST NOT 直接依赖系统语音框架；Core 层 MUST NOT 引入音频框架。

#### Scenario: View depends on the protocol only

- **WHEN** 检查界面层对发音的依赖
- **THEN** 只出现发音服务协议，不出现系统语音框架的类型

#### Scenario: Recording implementation verifies calls in tests

- **WHEN** 单元测试注入记录型发音实现并触发朗读
- **THEN** 测试断言朗读文本与语言正确、停止调用被记录

### Requirement: No audio output is asserted and no speech scoring exists

自动化测试 MUST NOT 断言音频输出或可听效果；本变更 MUST NOT 提供录音、发音评分或语音查词。

#### Scenario: UI test only taps the speaker button

- **WHEN** UI 测试点击发音入口
- **THEN** 只验证界面不崩溃与流程继续，不断言声音内容

#### Scenario: No recording capability is exposed

- **WHEN** 检查发音相关界面与权限声明
- **THEN** 不存在录音入口，也不申请麦克风权限
