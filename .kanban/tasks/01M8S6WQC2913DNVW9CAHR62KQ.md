---
assignees:
- claude-code
position_column: todo
position_ordinal: '80'
title: sendMessageGivesTheDraftToTheHostOneTime passes its 30-second wait under load
---
## What
On 2026-12-01 a full `swift test` on main 7dbc04c9 had 1 issue: `ThreadComposerCommandTests.sendMessageGivesTheDraftToTheHostOneTime` (`Tests/AgentViewKitTests/Thread/ThreadComposerCommandTests.swift:297`), "the change never came" from `await ObservationWait.until { fixture.draft.text.characters.isEmpty }`. A Testudo UI run loaded the Mac at the same time. Alone, the suite passes 3/3.

This is the same kind of fault as ^rx6m72d: the change comes only after one or more main-actor turns, and under load (Swift Testing runs many main-actor tests at once; one turn took up to 18 s, see `Tests/AgentViewKitTests/Helpers/PendingRunLoopBlocks.swift`) the 30 s guard of the wait passes.

Find which step clears the draft after `performSend()` (the composer submit path), and make the test certain: drive that step directly, or wait on an awaitable that ends exactly when the submit ends (as `finishPendingHeights()` in ^rx6m72d). Search the other tests for the same pattern (an `ObservationWait.until` whose change needs a later main-actor turn) and list them on this card.

## Acceptance Criteria
- [ ] The cause is named on this card.
- [ ] The test waits on no guard that load can pass: no sleep, poll, retry, clock or time limit as the wait.
- [ ] `swift test --filter ThreadComposerCommandTests` passes 5/5, and 1 full `swift test` is green.

## Tests
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #test