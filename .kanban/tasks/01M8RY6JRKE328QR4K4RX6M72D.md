---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8s2cps555m0fy6fcvf06b34
  text: |-
    Cause (found 2026-12-01): the new cached height does not come from a layout. The height cache (TranscriptRowHeights) copies each entry in `withObservationTracking`. A write to the store of the expanded blocks (Expand All) fires the change callback in the `willSet` of the value. The old callback started an unstructured main-actor job, `Task { @MainActor in self?.entryChanged(entry) }`. Only that job copied the entry again and started the drain task. The drain task then sent the row to the worker actor and published the height on a further main-actor turn. Thus the new height needed at least 2 main-actor turns after the toggle. A run-loop pass does not run main-actor jobs, so `thread.settle()` did not bring the height (this is why the try with settle failed 3/3). Under the load of a full run, a main-actor turn took up to 18 s, so 2 turns passed the 30 s guard of `ObservationWait.until`.

    Fix (minimal, behavior-neutral product change in Sources/AgentViewKit/Thread/TranscriptRowHeights.swift): the change callback now records the changed entry synchronously (`MainActor.assumeIsolated`, the same pattern as TranscriptRowMountQueue.releaseOnEdit on the same row content) in `changedEntries`, and starts one main-actor job that copies the changed entries (`copyChangedEntries()`). In the app, the copy still occurs in a later main-actor job, as before. `finishPendingHeights()` now first copies the changed entries synchronously, then awaits the drain task. This agrees with its doc ("each row that changed"); only tests call it.

    Test: the wait `ObservationWait.until { height != before }` is replaced by `await cache.finishPendingHeights()` (an await on the worker, with no clock and no time limit, as `MovingThread.makeCached` does with `computeHeights`), then `thread.settle()`, then a synchronous `try #require` that the cached height changed, then the existing `#expect` of no mismatch. The unused `import EditorTestSupport` is removed.

    RED: before the product change, the new test failed at once (cached height 40.0 == before 40.0, 0.34 s), because the copy job had not run.
  timestamp: 2026-12-01T15:08:24.229667+00:00
- actor: claude-code
  id: 01m8s2d4e4bnn8pz52pg2dgr8q
  text: |-
    ### implement — changed
    - evidence: 2 files — Sources/AgentViewKit/Thread/TranscriptRowHeights.swift (changed entries recorded synchronously; finishPendingHeights copies them first), Tests/AgentViewKitTests/Thread/ConversationDefaultExpandedBlocksTests.swift (await cache.finishPendingHeights() in place of the 30 s ObservationWait; require that the cached height changed; unused import removed). RED 1/1 before the product change (height 40.0 == before). `swift test --filter ConversationDefaultExpandedBlocksTests`: 5/5 runs passed (6 tests each), plus 1 run after the import removal. Full `swift test`: 2/2 runs green (2294 tests in 286 suites + 58 tests in 12 suites, exit 0). Not committed.
    - next: review
  timestamp: 2026-12-01T15:08:38.212952+00:00
- actor: claude-code
  id: 01m8s2gg9ej27vef094hrhv4q8
  text: |-
    ### review — clean
    - evidence: `review sha 73f05498~1..73f05498`: 0 findings (7 attempted, 0 failed). 2 source files reviewed. Project rules checked: the test waits on `finishPendingHeights()` and uses no sleep, poll, retry, clock or time limit. No source-scan test. No new target. No AppKit in product code. Implementer evidence: filter 5/5 green, 2 full `swift test` runs green (2294 + 58).
    - next: none. The task is done.
  timestamp: 2026-12-01T15:10:28.654241+00:00
position_column: done
position_ordinal: ffffffffde80
title: expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges fails in some full runs on a 30-second time limit
---
## What
On 2026-12-01, in the worktree of ^pjfzep0, one full `swift test` of 2 had 2 issues in `ConversationDefaultExpandedBlocksTests.expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges()`:
- `ConversationDefaultExpandedBlocksTests.swift:129`: "the change never came: the time limit of 30.0 seconds passed, or the task was cancelled".
- `ConversationDefaultExpandedBlocksTests.swift:132`: `try Self.heightMismatches(in: thread).isEmpty` was not evaluated.

The other full run passed (2286 tests). Another agent ran `swift test` in the main checkout at the same time. The change of ^pjfzep0 touches only the mouse-move test helper, so it did not cause this. Log: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/cb6ea94a-55e6-4196-a95c-8572bfe4fa85/scratchpad/full1.log`.

The test waits with a time limit. The test rules forbid a clock or a time limit: a test waits only on a certain event.

## Cause
The height cache (`TranscriptRowHeights`) copied a changed entry only in an unstructured main-actor job that the change callback of its observation started. Then the drain task computed the row on the worker and published the height on a further main-actor turn. Thus the new height needed 2 or more main-actor turns after Expand All. Under the load of a full run, a main-actor turn took up to 18 s, so the 30 s guard of `ObservationWait.until` passed. A run-loop pass (`thread.settle()`) runs no main-actor job, so it cannot bring the height.

## Acceptance Criteria
- [x] The cause of the missed change is found and named on this card.
- [x] The test waits only on a certain event, with no time limit.
- [x] The test passes in 2 full runs of `swift test`.

## Tests
- [x] `swift test`: green. #bug #test