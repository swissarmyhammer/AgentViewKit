---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffff480
title: A width step does not compute the heights of all rows again (slow inspector opening)
---
## What
User bug via Testudo: "the inspector opening is incredibly slow". When the inspector opens, the chat width animates. In `Sources/AgentViewKit/Thread/TranscriptRowHeights.swift`, each width step (`update(entries:width:rowsInView:)` → `register`) drops the published height of each row, so each row of the stack lays out again, and it queues each row for the worker. Measured: 6–9 ms per width step for the bare chat with 200 turns.

Change:
- A width step keeps the published heights as estimates, and drops only the exact heights (they are for the old width).
- A width step queues only the rows in view and `widthStepReach` rows on each side of them. The far rows wait in a deferred set. When the drain has done the queued rows and the width did not change, the drain queues the deferred rows.
- A deferred row that comes into view (`noteRowsInView`) goes into the queue.

## Acceptance Criteria
- [ ] One width step with 800 entries queues at most the rows in view plus `2 × widthStepReach` rows.
- [ ] After a width step, a far row keeps its published height, and has no exact height at the new width.
- [ ] After the width settles, each row has its exact height at the new width.

## Tests
- [ ] `Tests/AgentViewKitTests/Thread/TranscriptRowWidthStepTests.swift` (new): the four criteria above, and a far row that comes into view is queued.
- [ ] `swift test` in the repo root: all pass.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug