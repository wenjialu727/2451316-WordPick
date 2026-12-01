# app-shell Specification

## Purpose
Defines the iOS app shell: a three-tab SwiftUI navigation surface that opens on the WordPick tab and exposes placeholder entry points for capture, the wordbook with an empty-state and count, and a review entry.

## Requirements

### Requirement: App launches into the WordPick tab

The app SHALL present the "拾词" (WordPick) tab as the active tab immediately after launch, before any user interaction.

#### Scenario: Fresh launch lands on the WordPick tab

- **WHEN** the user launches the app for the first time
- **THEN** the "拾词" tab is selected and its content is visible

### Requirement: Three tabs are switchable

The app SHALL display three tabs — "拾词", "生词本", and "复习" — and SHALL allow the user to switch between them by tapping.

#### Scenario: Switch to the WordBook tab

- **WHEN** the user taps the "生词本" tab
- **THEN** the WordBook tab content becomes visible and the "拾词" tab is no longer active

#### Scenario: Switch to the Review tab

- **WHEN** the user taps the "复习" tab
- **THEN** the Review tab content becomes visible

### Requirement: WordPick tab exposes two capture entry points

The WordPick tab SHALL display two entry buttons labeled "拍照识别" and "相册导入" that start the real capture flow defined by the `capture` capability.

#### Scenario: Both capture entry buttons are present

- **WHEN** the WordPick tab is visible
- **THEN** both a "拍照识别" button and a "相册导入" button are present

#### Scenario: Library entry starts the picker

- **WHEN** the user taps "相册导入"
- **THEN** the photo picker is presented

### Requirement: WordBook tab shows empty state and word count

The WordBook tab SHALL show an empty-state message when the wordbook contains no words, and SHALL display the current count of collected words.

#### Scenario: Empty wordbook shows the empty state

- **WHEN** the wordbook has zero words and the user opens the "生词本" tab
- **THEN** an empty-state message is visible

#### Scenario: Word count reflects the collection

- **WHEN** the wordbook contains N words and the user opens the "生词本" tab
- **THEN** the displayed count equals N

### Requirement: Review tab exposes a placeholder entry

The Review tab SHALL display a placeholder entry for starting a review session; activating it SHALL show a placeholder indication rather than starting a real review in this batch.

#### Scenario: Review tab shows the placeholder entry

- **WHEN** the user opens the "复习" tab
- **THEN** a review entry control and a placeholder indication are visible
