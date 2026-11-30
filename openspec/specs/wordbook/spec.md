# wordbook Specification

## Purpose
Defines the wordbook repository abstraction (with an in-memory implementation for this batch) and the spaced-repetition scheduler that advances or resets a word's next review date.

## Requirements

### Requirement: WordBookRepository protocol

The system SHALL define a `WordBookRepository` protocol exposing operations to add a `WordEntry`, update an existing entry, and fetch entries (all entries and by identifier).

#### Scenario: Add then fetch returns the entry

- **WHEN** an entry is added to the repository and then fetched by its identifier
- **THEN** the fetched entry equals the added entry

#### Scenario: Update replaces the existing entry

- **WHEN** an existing entry is updated with new field values
- **THEN** fetching it returns the updated values and the total count is unchanged

### Requirement: In-memory repository implementation

This batch SHALL provide an `InMemoryWordBookRepository` that stores entries in memory and satisfies the `WordBookRepository` protocol; its data SHALL NOT persist across process launches in this batch.

#### Scenario: In-memory store is non-persistent

- **WHEN** entries are added and the process restarts with a fresh repository instance
- **THEN** the fresh instance contains no entries

### Requirement: Fixed review intervals advance on success

The system SHALL define a `ReviewScheduler` protocol that computes the next review date; the `FixedIntervalReviewScheduler` SHALL advance through the intervals 1, 3, 7, 14, and 30 days on each successful review, and SHALL remain at 30 days once the final interval is reached.

#### Scenario: Success advances through the interval ladder

- **WHEN** a word is reviewed successfully repeatedly starting from the first interval
- **THEN** the applied interval sequence is 1, 3, 7, 14, 30 days and stays at 30 days on further successes

### Requirement: Failed review resets to one day

When a review is marked failed, the scheduler SHALL reset the next interval to 1 day regardless of the current position in the ladder.

#### Scenario: Failure from any step resets to one day

- **WHEN** a word at the 14-day interval is reviewed as failed
- **THEN** the next review is scheduled 1 day from the review date
