---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges fails in some full runs on a 30-second time limit
---
## What
On 2026-12-01, in the worktree of ^pjfzep0, one full `swift test` of 2 had 2 issues in `ConversationDefaultExpandedBlocksTests.expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges()`:
- `ConversationDefaultExpandedBlocksTests.swift:129`: "the change never came: the time limit of 30.0 seconds passed, or the task was cancelled".
- `ConversationDefaultExpandedBlocksTests.swift:132`: `try Self.heightMismatches(in: thread).isEmpty` was not evaluated.

The other full run passed (2286 tests). Another agent ran `swift test` in the main checkout at the same time. The change of ^pjfzep0 touches only the mouse-move test helper, so it did not cause this. Log: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/cb6ea94a-55e6-4196-a95c-8572bfe4fa85/scratchpad/full1.log`.

The test waits with a time limit. The test rules forbid a clock or a time limit: a test waits only on a certain event.

## Acceptance Criteria
- [ ] The cause of the missed change is found and named on this card.
- [ ] The test waits only on a certain event, with no time limit.
- [ ] The test passes in 2 full runs of `swift test`.

## Tests
- [ ] `swift test`: green. #bug #test