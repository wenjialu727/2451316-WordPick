# WordPick

**Point the camera at an English page, get the words that actually matter.**

WordPick is an iOS app for Chinese students preparing for IELTS, CET-4/6: photograph or import a page of English text, let on-device OCR find the words, see exam-level words marked on the page, ask for a structured explanation of any sentence, and keep the new words in a spaced-repetition word book.

<p>
  <img alt="CI" src="https://github.com/wenjialu727/2451316-WordPick/actions/workflows/ci.yml/badge.svg">
  <img alt="Platform" src="https://img.shields.io/badge/platform-iOS%2017%2B-blue">
  <img alt="Swift" src="https://img.shields.io/badge/swift-6.0-orange">
</p>

## Features

| | Feature | What it does |
|---|---|---|
| **F1** | Capture & mark | Camera or photo library → document rectification → word-level OCR → every word boxed on the page, coloured by exam band (CET-4 / CET-6 / IELTS / C2), with a per-shot count of new words |
| **F2** | Explain this sentence | Tap a word to select its sentence, then get a structured explanation: grammar points, semantic reading, difficult words. Online (DeepSeek) when a key is configured, offline dictionary fallback otherwise |
| **F3** | Word book & review | Add the unmarked words of a sentence in one tap, review them on flashcards (front → reveal → known / fuzzy / unknown), let a fixed-interval scheduler decide what is due next, shake to review, tap to hear the pronunciation |

## Technical highlights

| Requirement | Where it lives |
|---|---|
| On-device AI / language processing | `NLTagger` lemmatization, `Vision` word-level OCR, offline dictionary of 8,450 entries |
| Sensor input | `CoreMotion` shake detection (threshold + debounce as a pure Core state machine) |
| Networking & concurrency | `URLSession` async/await against an OpenAI-compatible chat completions API, Swift 6 strict concurrency, `actor`-isolated disk cache |
| Image & media | `Vision` rectangle detection + perspective correction, `AVSpeechSynthesizer` pronunciation |

## Architecture

Three layers, so the domain logic is testable without a simulator:

```
┌─────────────────────────────────────────────────────────────┐
│ iOS app (SwiftUI + MVVM)                                    │
│   Home · Word book · Review tabs                            │
│   ViewModels: @MainActor + ObservableObject                 │
├─────────────────────────────────────────────────────────────┤
│ WordPickCore (Swift package, platform independent)          │
│   Domain models · repository protocols · review scheduler   │
│   Vocabulary index · lemmatizer · sentence segmenter        │
│   Tutor service contract · DeepSeek client · disk cache     │
├─────────────────────────────────────────────────────────────┤
│ WordPickVision (Swift package)                              │
│   Rectangle detection · perspective correction · word OCR   │
└─────────────────────────────────────────────────────────────┘
          ▲                                    ▲
          │ golden dataset + ground truth      │ UI tests
   WordPickDatasetEvaluator              XCTest / XCUITest
```

The Xcode app target compiles the same `Sources/WordPickCore` files as the Swift package — one copy of the code, two build paths.

## Getting started

Requirements: Xcode 16+, iOS 17 simulator or device. Python 3.10+ only for the dataset/vocabulary generation scripts.

```bash
git clone https://github.com/wenjialu727/2451316-WordPick.git
cd 2451316-WordPick
open WordPick.xcodeproj          # build & run the WordPick scheme
```

Command-line checks (the same commands CI runs):

```bash
swift test                                   # Core + Vision unit tests
swift run WordPickDatasetEvaluator           # OCR evaluation over dataset/
npx --no-install openspec validate --all --strict
```

### Optional: enable the online tutor

Without a key the app runs fully offline: explanations are assembled from the bundled dictionary and every card is labelled `offline fallback`. To enable the online path, provide a DeepSeek key in one of these ways (first match wins):

1. launch argument `--tutor-api-key <key>`
2. environment variable `WORDPICK_DEEPSEEK_API_KEY`
3. `UserDefaults` key `deepseekAPIKey`

No key is ever committed to this repository, and the key never appears in logs or error messages.

## Screenshots

| Capture & mark | Sentence explanation | Word book | Review |
|---|---|---|---|
| _screenshot placeholder — `docs/screenshots/capture.png`_ | _`docs/screenshots/tutor.png`_ | _`docs/screenshots/wordbook.png`_ | _`docs/screenshots/review.png`_ |

Screenshots are taken from real CI runs (`ui-screenshots` artifact of the `ci.yml` workflow) and copied into `docs/screenshots/`; no mock-ups are used.

## Repository layout

```
Sources/WordPickCore/            domain models, services, bundled vocabulary resources
Sources/WordPickVision/          crop + OCR pipeline
Sources/WordPickDatasetEvaluator/ OCR evaluation CLI (P / R / F1 + CER)
Tests/                           unit tests (Core, Vision)
UITests/                         end-to-end UI tests (T01–T09)
iOS/                             SwiftUI app: views, view models, composition root
dataset/                         synthetic pages + ground truth, real photo entries
docs/                            demo script, screenshots
scripts/                         dataset, vocabulary import and CI helper scripts
openspec/                        capability specs and change proposals
```

## Quality gates

Every push runs six CI stages on a macOS runner: spec validation, unit tests, dataset evaluation, app build, UI tests, and artifact upload. UI tests cover the tab shell, capture entries, seeded-image recognition, word marking, sentence explanation and the full word-book / review loop. OCR is treated as probabilistic: quality is tracked with a golden dataset and ground-truth metrics rather than string assertions in unit tests.

Language data is never invented. Word meanings, phonetics and band assignments come from the ECDICT dataset at a pinned commit (see `Sources/WordPickCore/Resources/Vocab/LICENSE-ECDICT`); anything unverifiable is left empty or marked `unknown`.

## Deliverables

- `WordPick.xcodeproj` — buildable iOS app plus UI test target
- `Sources/WordPickCore`, `Sources/WordPickVision` — Swift packages with unit tests
- `Sources/WordPickDatasetEvaluator` — OCR evaluation CLI
- `dataset/` — sample pages, ground truth and the evaluation report pipeline
- `openspec/` — capability specs and archived change proposals
- `docs/demo-script.md` — five-minute demonstration script
- `.github/workflows/ci.yml` — the six-stage CI pipeline

## License

Source code: MIT. Bundled dictionary data: ECDICT (MIT), full text in `Sources/WordPickCore/Resources/Vocab/LICENSE-ECDICT`.
