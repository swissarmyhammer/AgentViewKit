---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: The mouse-move hover tests fail in some full runs
---
## What
On 2026-12-01, a full `swift test` gave 5 failures, and the next full run on the same tree passed (2288 tests). The same 5 tests failed on HEAD with the diff of ^p5npqh6 stashed, so the change did not cause them. Each test passes alone. With a filter on their 4 suites together, they failed in 3 of 4 runs.

The tests send a real mouse move, and SwiftUI drops the move, so no hit test happens and no editor mounts:
- `aMouseMoveIntoAWaitingRowAtRestMakesTheRowReal`
- `aRowKeepsItsHeightWhenAMouseMoveMountsIt`
- `theMountThatAMouseMoveStartsParsesNoText`
- `aMouseMoveIntoARowAtRestMountsTheEditorOfThatRowOnly`
- `aLiveMotionHitTestsNoHoverResponderOfARow`

A possible cause, not confirmed: hover state for the whole process stays from an earlier test (see card ^y4ym5m4 and commit 1199fa57), or the move has the same place as the last move, so SwiftUI does not send it. The helper is `Tests/AgentViewKitTests/Helpers/MouseMoves.swift`. A later timestamp on each event did not help. Logs: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/cb6ea94a-55e6-4196-a95c-8572bfe4fa85/scratchpad/unit.log`.

## Acceptance Criteria
- [ ] The cause is found and named on this card.
- [ ] The 5 tests pass in 5 runs of `swift test --filter` on their 4 suites together, and in 2 full runs of `swift test`.
- [ ] The tests stay certain: no sleep, poll, retry or clock.

## Tests
- [ ] Change the helper or the tests so that each mouse move reaches SwiftUI, whatever ran before.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #test