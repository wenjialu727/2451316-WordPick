# Demo script — WordPick (5 minutes)

Live demo, no network required. The offline path is the primary path: with no tutor key configured,
every explanation is assembled from the bundled dictionary and labelled `离线降级` (offline fallback).

## Before you start

- Build and run the **WordPick** scheme on a device or simulator (iOS 17+).
- Keep a tutor key unset for the offline demo. To also show the online path, add
  `--tutor-api-key <key>` as a launch argument in the scheme editor.
- Have the demo page ready in the photo library, or use the seeded-image launch argument:

```
--uitest-seed-image <absolute path to dataset/images/page-01.png>
```

That argument skips the camera step and goes straight to recognition, which keeps the demo reproducible.

## Pages

| Role | Page | Why |
|---|---|---|
| Main flow | `dataset/images/page-01.png` | Synthetic 1200×1600 page, ~100% OCR accuracy, so the marking and counts look clean |
| Backup | `dataset/images/page-03.png` | Longer passage in case the first run is short |
| Authenticity | `dataset/images/real-01.jpg` (added later) | A real photograph of a public-domain article page, to show the pipeline is not tuned to synthetic input |

`--uitest-seed-image` points at a file path, so the same page can be swapped without touching code.

## Steps

### 1. Capture (about 40 s)

1. Open the **拾词** tab.
2. Point the camera at an English page, or tap **相册导入** and pick the demo page.
3. Expected: the page is rectified, then the words appear boxed on the image.

Say: "F1 拍文取词 —— 在设备上做矩形检测、透视矫正和词级 OCR。"

### 2. Read the marking (about 40 s)

1. Point at the statistics row: `识别到 N 个词`, `词框 N 个`, `生词 N 个`.
2. Point at the colours: basic words are grey outlines with no fill; CET-4 blue, CET-6 green,
   IELTS orange, C2 purple, ungraded red, each with a translucent fill.
3. Pick a basic word and a highlighted word to contrast.

Say: "词按考试等级着色，颜色只是辅助，等级本身也保存在数据里。词形还原走 NLTagger，再用内置词表验证，验证不通过才退回规则实现。"

### 3. Explain a sentence (about 60 s)

1. Tap any highlighted word — the whole sentence is selected and highlighted.
2. Tap **讲解这句**.
3. Expected: the view scrolls to the explanation card with three sections — 语法结构 / 语义解读 / 难词 —
   and a source label `离线降级`.

Say: "F2 讲句答疑。断网时用内置词典拼出难词与音标，语法结构留空并明确标注离线降级，不编造内容。配置 key 时同一入口走 DeepSeek，结果会落盘缓存，第二次同一句直接命中。"

### 4. Save to the word book (about 40 s)

1. Tap **加入生词本**.
2. Expected: `已加入 N 个生词，可在生词本查看`.
3. Switch to the **生词本** tab.

Say: "按 lemma 去重，只收这一句里的生词；词形、音标、等级、加入时间、复习状态都在列表里。"

### 5. Review (about 60 s)

1. Switch to the **复习** tab, note `待复习 N 个`.
2. Tap **开始复习** (or shake the device on hardware — the button is the simulator fallback).
3. Front shows the word only; tap **显示释义**, then rate with 认识 / 模糊 / 不认识.
4. Finish one or two cards, then show the summary line.

Say: "F3 生词本复习闭环。调度是固定间隔阶梯，认识就前进一档，模糊和不认识回到第一档。"

### 6. Wrap-up (about 30 s)

1. Tap a speaker button in the word book to play the pronunciation.
2. Show the README, the CI badge, and the green pipeline.

Say: "全部逻辑在 Core 层单测，界面有 T01–T09 端到端测试，OCR 质量用带真值的数据集评测，CI 六阶段每次推送都跑。"

## Fallbacks

| Problem | Do this |
|---|---|
| OCR finds nothing | Use the seeded-image launch argument with `page-01.png` |
| Explanation shows an error | Check that no key is set (offline path), or remove the key to force fallback |
| Review tab has nothing due | Tap **随机复习** to pull a random word |
| Simulator without motion | Shake is replaced by **随机复习**; say so explicitly |
| Projector colours look flat | Point at the outline widths (1 pt vs 2.5 pt) instead of colour alone |

## Do not

- Do not claim the app grades pronunciation — it only plays audio.
- Do not claim cloud sync or cross-device word books — storage is in memory.
- Do not read out model output as if it were verified fact; the grammar section is empty offline by design.
