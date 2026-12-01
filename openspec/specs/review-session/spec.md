# review-session Specification

## Purpose
Defines the spaced-review session: how the queue is built, how the card advances from recall to self-rating, how ratings drive the existing scheduler, and what the session reports at the end.

## Requirements

### Requirement: The review queue is deterministic and due-first

复习队列 SHALL 只纳入到达复习时间的条目，并按「下次复习时间 → 加入时间 → lemma」排序；同一批输入 MUST 始终得到相同顺序。

#### Scenario: Only due entries are queued

- **WHEN** 生词本中部分条目未到复习时间
- **THEN** 这些条目不出现在本次复习队列中

#### Scenario: Order is stable for identical timestamps

- **WHEN** 多条条目的下次复习时间与加入时间完全相同
- **THEN** 它们按 lemma 排序，顺序在重复运行中保持一致

### Requirement: The session advances front to back before rating

复习会话 SHALL 先展示词形（正面）并隐藏释义，用户翻面后 SHALL 展示释义与音标（反面），只有处于反面时才允许自评；未翻面时的自评请求 MUST 被忽略。

#### Scenario: Front hides the meaning

- **WHEN** 会话进入一张新卡片
- **THEN** 只显示词形，释义不可见

#### Scenario: Reveal shows the meaning

- **WHEN** 用户翻面
- **THEN** 释义与音标变为可见

#### Scenario: Rating before reveal is ignored

- **WHEN** 用户尚未翻面就触发自评
- **THEN** 会话状态不变，仍停留在正面

### Requirement: Ratings drive the existing scheduler and are persisted

自评 SHALL 映射为调度器的成功 / 失败语义（认识为成功，模糊与不认识为失败），会话 MUST 用调度结果更新条目的复习状态与下次复习时间并写回仓库。

#### Scenario: Known rating advances the interval

- **WHEN** 用户评价「认识」
- **THEN** 该条目按调度器的成功结果更新状态与下次复习时间，并写回生词本

#### Scenario: Unknown rating resets the step

- **WHEN** 用户评价「不认识」
- **THEN** 该条目按调度器的失败结果更新，下次复习时间不延后

### Requirement: Session reports a summary at the end

会话结束 SHALL 给出本次复习统计，至少包含总条数与「认识 / 模糊 / 不认识」三类计数，且三类计数之和 MUST 等于总条数。

#### Scenario: Summary matches rated cards

- **WHEN** 用户评完队列中的全部卡片
- **THEN** 统计显示总条数，且三类计数之和等于总条数

#### Scenario: Session ends after the last card

- **WHEN** 最后一张卡片被评价
- **THEN** 会话进入结束状态，不再有当前卡片

### Requirement: Empty due queue is reported and offers a random fallback

到期词为零时复习入口 SHALL 提示当前无待复习词，并 MUST 提供一次随机词复习入口，避免用户卡在空态。

#### Scenario: No due words shows a message

- **WHEN** 生词本中没有到期条目
- **THEN** 复习页显示无待复习提示，开始复习按钮不可用

#### Scenario: Random review still works

- **WHEN** 用户在无到期词时触发随机复习
- **THEN** 会话以生词本中的随机条目开始，而不是停留在空态
