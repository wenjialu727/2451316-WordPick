# data-model Specification

## Purpose
Defines the core domain models of WordPick — word entries, passages, and the wordbook — together with the review-state and word-band enumerations, establishing their serialized shape and value semantics.

## Requirements

### Requirement: WordEntry carries its required fields

A `WordEntry` SHALL expose the fields `lemma`, `surfaceForm`, `band` (of type `WordBand`), `phonetic`, `meanings`, `source`, `addedAt`, `reviewState` (of type `ReviewState`), and `nextReviewAt`.

#### Scenario: WordEntry preserves all field values

- **WHEN** a `WordEntry` is constructed with a value for every field
- **THEN** each field is readable and equals the value it was constructed with

### Requirement: Passage carries its required fields

A `Passage` SHALL expose the fields `id`, `title`, `createdAt`, `imageName`, and `fullText`.

#### Scenario: Passage preserves all field values

- **WHEN** a `Passage` is constructed with a value for every field
- **THEN** each field is readable and equals the value it was constructed with

### Requirement: WordBook holds entries and statistics

A `WordBook` SHALL hold a collection of `WordEntry` values and SHALL expose statistics over them, including the total count and the count grouped by `ReviewState`.

#### Scenario: WordBook reports total and grouped counts

- **WHEN** a `WordBook` contains entries in multiple review states
- **THEN** its total count equals the number of entries and each per-state count matches the entries in that state

### Requirement: ReviewState enumeration

`ReviewState` SHALL consist of exactly the cases `new`, `learning`, and `mastered`.

#### Scenario: ReviewState has exactly three cases

- **WHEN** the set of `ReviewState` cases is enumerated
- **THEN** it contains exactly `new`, `learning`, and `mastered`

### Requirement: WordBand enumeration

`WordBand` SHALL consist of exactly the cases `basic`, `cet4`, `cet6`, `ielts`, `c2`, and `unknown`.

#### Scenario: WordBand has exactly six cases

- **WHEN** the set of `WordBand` cases is enumerated
- **THEN** it contains exactly `basic`, `cet4`, `cet6`, `ielts`, `c2`, and `unknown`

### Requirement: Models are Codable and Equatable

`WordEntry`, `Passage`, `WordBook`, `ReviewState`, and `WordBand` SHALL conform to `Codable` and `Equatable`; encoding a value and then decoding it SHALL yield an equal value.

#### Scenario: Codable round-trip preserves equality

- **WHEN** a `WordEntry` (and likewise `Passage` and `WordBook`) is encoded and then decoded
- **THEN** the decoded value is equal to the original

### Requirement: Models are Sendable where possible

`WordEntry`, `Passage`, `WordBook`, `ReviewState`, and `WordBand` SHALL be `Sendable` unless a contained type prevents it; any type that cannot be `Sendable` SHALL be documented with the reason.

#### Scenario: Value types cross concurrency domains

- **WHEN** a conforming model value is passed across actor boundaries
- **THEN** the compiler accepts it without a `Sendable` error
