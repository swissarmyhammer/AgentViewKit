---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8rxhvp02smsykexpprt0t0h
  text: |-
    Research done. The cause is found.

    Cause: SwiftUI `NSHostingView.sendHoverEvent(_:phase:)` drops each hover event that is not terminal (the enter and each move) while `+[NSCursor _isHidden]` is true. Only the exit (a terminal phase) gets through. `_isHidden` tells if the cursor of the window server is hidden. The frontmost app hides the cursor while the user types (for example a terminal with "hide the mouse while typing"), and the cursor stays hidden until the real mouse moves. Thus the state is outside the test process, not from an earlier test.

    Evidence:
    - Disassembly of sendHoverEvent (lldb, macOS of 2026-12-01): after the type check of the event and the tracking-area check (for the enter and exit types only), it calls `EventPhase.isTerminal`; for a phase that is not terminal it calls `objc_opt_self(NSCursor)` and `_isHidden`, and returns false when that is true. The `window`, `frame`, `timestamp` and `locationInWindow` reads come after.
    - Counting swizzles on NSEvent/NSWindow/NSApplication during a send: in a failed run, `locationInWindow` and `timestamp` were read only one time (the exit), not one time for each event. So SwiftUI stopped before it read the place of the event.
    - A loop of 43 runs of the 4 suites: 14 failed, all in a row, and all while the real cursor stayed still at the same place (the user typed); 29 passed while the cursor moved. Each failed run failed all 5 tests from the first send.
    - Not the cause: the order of the tests, a nested run-loop pass, CPU load (24 busy loops, 4 of 4 passed), the modifier keys (each modifier forced on, 5 of 5 passed), the place of the cursor itself (forced place, passed), the window number (-1 for each window, the same in passed and failed runs).
    - `NSCursor.hide()` and `setHiddenUntilMouseMoves(true)` in a background process do not change `_isHidden`, so a test cannot hide the cursor in a public way.
  timestamp: 2026-12-01T13:43:50.208478+00:00
- actor: claude-code
  id: 01m8ry7n0fxfghpjxnh807erg0
  text: |-
    Implementation landed in commit 81ca79a4 on branch worktree-agent-a6cfc975674314b5b (not pushed, not merged).

    TDD: `MouseMovesTests.aMoveUnderAHiddenCursorHitTestsTheHoverResponder` failed first (probe.hitTests.value == 0 with the cursor hidden by the test), then passed after `MouseMoves.send` sent its events with a visible cursor. That RED also confirms the cause: a hidden cursor alone makes SwiftUI drop the moves.

    Proof:
    - 4 suites with `swift test --filter`: 5 of 5 runs passed (26 tests each). Before that, 2 of 2 runs passed with the cursor forced hidden for the whole process outside each send (a temporary local change, reverted).
    - Full `swift test`: run 1 had the 5 tests and the new test pass, and 2 issues in `ConversationDefaultExpandedBlocksTests.expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges` (a 30-second time limit passed; another agent ran `swift test` at the same time). Run 2 passed: 2286 tests in 285 suites, plus 58 tests in 12 suites. New card ^rx6m72d for the time-limit failure. Thus the item "`swift test`: green" stays open until that card is done.

    Note for ^y4ym5m4 and commit 1199fa57: the earlier diagnosis (an enter with no exit keeps hover state for the process) is probably the same hidden-cursor cause. The exit that 1199fa57 added stays, because a tracking area gives it.

    ### implement — changed
    - evidence: commit 81ca79a4; 3 files — Tests/AgentViewKitTests/Helpers/CursorOverride.swift (new), Tests/AgentViewKitTests/Helpers/MouseMovesTests.swift (new), Tests/AgentViewKitTests/Helpers/MouseMoves.swift; filter on 4 suites 5/5 passed; full swift test 1 of 2 green (other run: unrelated ^rx6m72d)
    - next: /review
  timestamp: 2026-12-01T13:55:44.271332+00:00
- actor: claude-code
  id: 01m8ryd6sg7n9hcyje6tdb1aw0
  text: |-
    ### review — clean
    - evidence: `review sha 81ca79a4~1..81ca79a4`. 3 files reviewed. 0 findings (0 confirmed, 2 refuted). The added lines have no sleep, poll, retry, clock, timeLimit or XCUITest. The added lines show no window, take no focus and read no source text. `Package.swift` did not change, thus there is no new target.
    - next: The task stays in review. The item "`swift test`: green" stays open until a full run on a quiet Mac. After that run, the orchestrator moves the task to done.
  timestamp: 2026-12-01T13:58:46.320890+00:00
- actor: claude-code
  id: 01m8s2ea644cbcx4xxz05k03cx
  text: |-
    ### test — green
    - Full `swift test` on main with the fix (81ca79a4) and ^rx6m72d (73f05498): 2 runs green, 2294 + 58 tests. The 5 mouse-move hover tests passed in each full run since the fix (also in the 08:28 run, which failed only on ^rx6m72d).
    - The last open item "`swift test`: green" is met; the review was clean. The task is done.
  timestamp: 2026-12-01T15:09:16.868056+00:00
position_column: done
position_ordinal: ffffffffdd80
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

## Cause (found 2026-12-01)
SwiftUI `NSHostingView.sendHoverEvent(_:phase:)` drops each hover event that is not terminal (the enter and each move) while `+[NSCursor _isHidden]` is `true`. That method reads the cursor of the window server, not the cursor of the test process. The front app hides that cursor while the user types, and the cursor stays hidden until the real mouse moves. Thus the tests failed in each run while the user typed, and passed after the mouse moved. The order of the tests, and the hover state of an earlier test, are not the cause.

Fix: `CursorOverride` (`Tests/AgentViewKitTests/Helpers/CursorOverride.swift`) replaces that class method one time in the process and gives the state of the test in the body of `withCursor(hidden:perform:)`. `MouseMoves.send` sends its events with a visible cursor. `MouseMovesTests` sends moves under a cursor that the test hides.

## Acceptance Criteria
- [x] The cause is found and named on this card.
- [x] The 5 tests pass in 5 runs of `swift test --filter` on their 4 suites together, and in 2 full runs of `swift test`.
- [x] The tests stay certain: no sleep, poll, retry or clock.

## Tests
- [x] Change the helper or the tests so that each mouse move reaches SwiftUI, whatever ran before.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #test