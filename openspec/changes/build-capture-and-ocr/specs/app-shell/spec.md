# Spec Delta

## MODIFIED Requirements

### Requirement: WordPick tab exposes two capture entry points

The WordPick tab SHALL display two entry buttons labeled "拍照识别" and "相册导入" that start the real capture flow defined by the `capture` capability.

#### Scenario: Both capture entry buttons are present

- **WHEN** the WordPick tab is visible
- **THEN** both a "拍照识别" button and a "相册导入" button are present

#### Scenario: Library entry starts the picker

- **WHEN** the user taps "相册导入"
- **THEN** the photo picker is presented
