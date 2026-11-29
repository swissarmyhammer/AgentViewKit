---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8kfqm2xv6ynv78xse0mqzgx
  text: |-
    ### research 2026-11-29
    - The kit has no animated scroll (no withAnimation on a scroll), so a user flick in `.animating` is not a likely cause. In `.animating`, rows are static anyway (`TranscriptRowMotion.isMoving`).
    - The harness (scratchpad `spike-rest/Tests/ScrollProfileTests/FlickDriver.swift`) calls `scrollWheel(with:)` synchronously from its display link, so it does not drop events.
    - The lost phase was in the FIRST flick (mounts at 0.25-1.3 s). The harness starts that flick in the first frame of the window, while the list can still apply its first scroll to the bottom (`ConversationView.scroll(to:)`, `ConversationLayout.scrollFirstTimeToBottom`). Under load 6.8 that start takes longer.
    - Next step: a hosted test that sends a began/changed wheel gesture to the list in the same frame as the first scroll to the bottom, and records the SwiftUI phases. If the phase is lost only there, the case is a flick in the first frame of a thread (rare in real use); then decide with the user if a fix is needed.
  timestamp: 2026-11-29T11:06:06.813757+00:00
- actor: claude-code
  id: 01m8kfth8knczg227x3jmf5t3a
  text: |-
    ### experiment 2026-11-29 — no repro in a hosted window
    - A hosted test (HostedViewHarness, orderInOffScreen) sent began + 20 changed wheel events to the NSScrollView of a 40-row ConversationView by `scrollWheel(with:)`, once in the first frame and once after 6 settle passes.
    - Result: the offset did not change (y 2276 in both cases) and the text view count stayed 7. The hosted window does not scroll from wheel events, so this test method cannot reproduce the lost phase. The file was removed.
    - Next step: reproduce with the real-scroll harness on the screen (scratchpad `spike-ab/run_ab_traces.sh`): one run where the first flick starts in the first frame, and one run with a settle wait before it. That needs the screen and a quiet machine.
  timestamp: 2026-11-29T11:07:42.227611+00:00
- actor: claude-code
  id: 01m8kr1avr31hntcw6rr0r1rap
  text: |-
    ### research 2026-11-29 (implement)
    - The trace file of the bad run (scratchpad `ab-rest-r2.json`) is gone: a later run at 05:28 wrote over it. That run and all other saved runs have 7 interacting, 7 decelerating and 7 idle phases. No saved run has the lost phase.
    - The supported condition: in the bad run, the virtual stack mounted new rows along the path of the first flick. The stack mounts rows from the scroll geometry of SwiftUI (`TranscriptScrollOffset`, the reports of the rows in view). Thus SwiftUI DID give the scroll geometry on each frame, but the phase stayed `.idle` for that flick (no `.interacting`, and no `.decelerating` either, because a `.decelerating` phase is live and makes the rows static and wait). Condition: "the content offset changes on consecutive frames while the scroll phase stays idle". The leading cause stays the first flick in the first frame of the window, while the list applies its first scroll to the bottom. That cause is not proven without the real screen.
    - Existing tests move the clip view with no live notice (`MovingThread.scrollAtRest(to:)`, `showEachRowAtRest()`) and require the rows to be real at rest. They give no frame between the steps. Thus a free step alone must not start a motion.
    - Fix design (SwiftUI only): a "free step" is an offset change with the same content size, container size and insets, with an idle phase, and with no write of the list to its scroll position since the last offset change (`ConversationScrollPosition` write count). A free step in the frame after a free step starts a live motion with no phase (`TranscriptMotionState.noteUnphasedMotion()`). A frame with no free step begins the end (`endUnphasedMotion()`), and the next frame brings the rows to rest (`endMotion()`), as the normal end does. Any phase change takes the motion back to the phase path. The transform of the geometry returns a count that changes only on a free step, so a normal flick (live phase) runs no new action per frame.
  timestamp: 2026-11-29T13:31:13.656094+00:00
- actor: claude-code
  id: 01m8ks8cx0y5w6djbxabya6d5k
  text: |-
    ### implement — paused on HOLD (no test run yet)
    - The screen coordinator sent HOLD (no `swift test` until GO). GO did not come in more than 30 minutes, so the work stops at the RED step.
    - Done: RED tests in `Tests/AgentViewKitTests/Thread/TranscriptUnphasedMotionTests.swift` (9 unit tests of `TranscriptMotionState` and `TranscriptUnphasedScroll`, plus 1 test with a `MovingThread`: clip moves with no live notice and one `ManualFrames` frame between the steps, then a far step, and no editor in view). `swift build --build-tests` passes.
    - TEMPORARY: `Sources/AgentViewKit/Thread/TranscriptRowMotion.swift` ends with a block marked `RED STUB (card ^5tkkb4g)`. It has the API with no behavior, so the RED run fails on assertions. The implementation replaces it.
    - Implementation draft: scratchpad `unparsed-impl.swift` of this session (`TranscriptScrollSample`, `TranscriptUnphasedScroll`). Still to do after GO: run RED; put in the draft; add `isUnphased`/`phaseIsIdle`, `noteUnphasedMotion()`, `endUnphasedMotion()` to `TranscriptMotionState`; in ConversationView.swift (small edits only, the coordinator edits that file) add a write count to `ConversationScrollPosition.value`, `unphased.notePhase` in `noteScrollPhase`, the free-step count in the transform of `TranscriptScrollOffsetRecord`, and `noteFreeStep()` / `noteMotionFrame()` on the frames of `rowMounts`; run GREEN, the full `swift test`, and `swift format`.
  timestamp: 2026-11-29T13:52:33.696153+00:00
- actor: claude-code
  id: 01m8ks8nj5bhfrx331wz6pcgqk
  text: |-
    Correction: the draft file is `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/cb6ea94a-55e6-4196-a95c-8572bfe4fa85/scratchpad/unphased-impl.swift` (not `unparsed-impl.swift`).

    ### implement — stuck
    - evidence: no test run (HOLD from the screen coordinator, no GO); `swift build --build-tests` passes; files: Tests/AgentViewKitTests/Thread/TranscriptUnphasedMotionTests.swift (new, 10 tests), Sources/AgentViewKit/Thread/TranscriptRowMotion.swift (temporary RED stub)
    - next: after GO, run the RED test, then do the steps in the comment above
  timestamp: 2026-11-29T13:52:42.565080+00:00
- actor: claude-code
  id: 01m8ksw72z39nrbrm0yptcj6pm
  text: |-
    ### implementation landed 2026-11-29
    - RED: `swift test --filter TranscriptUnphasedMotion` with the API stub: 8 of 10 failed on their assertions. The mount test failed on "no editor in view" after its `#require` passed. The 2 tests that check that something does not happen passed on the stub.
    - GREEN: 10 of 10 pass. Full `swift test`: 2168 tests in 270 suites and 58 tests in 12 suites pass.
    - Files: `Sources/AgentViewKit/Thread/TranscriptRowMotion.swift` (`TranscriptScrollSample`, `TranscriptUnphasedScroll`, `TranscriptMotionState.isUnphased`, `noteUnphasedMotion()`, `endUnphasedMotion()`), `Sources/AgentViewKit/Thread/ConversationView.swift` (`ConversationScrollPosition.writeCount`, `unphased.notePhase` in `noteScrollPhase`, `noteFreeStep()`, `noteMotionFrame()`, the free-step count in the transform of `TranscriptScrollOffsetRecord`), `Sources/AgentViewKit/Thread/TranscriptRowStack.swift` (`TranscriptScrollOffset.record(_:)` returns nothing now), `Tests/AgentViewKitTests/Thread/TranscriptUnphasedMotionTests.swift` (new).
    - Trap found: `swift format -i -r Sources Tests` has no `.swift-format` configuration in this repo or above it, so it uses the default line length of 100 and rewrites about 408 files. I restored each file whose change was only from that format run (405 files: the file was the same as the default format of its HEAD text). I took the format changes out of my 3 files with a patch from the formatted HEAD to the current file. The code of the repo follows a line length of 120. A `.swift-format` file with `lineLength` 120 is necessary, or the format step of the workflow damages the tree. 9 of 60 sampled HEAD files change even at 120, so the real configuration differs in other settings too.
    - Behavior note: a scroll with no phase that has free steps in consecutive frames (for example a scroll by an assistive app, or a key repeat at the frame rate) is now a live motion too. Its rows wait in the queue, as the rows of a flick do. A single jump (minimap, page key) is no motion.
    - Not run: `swift test --package-path IntegrationTests`. The coordinator said to ask first.

    ### implement — changed
    - evidence: swift test 2168 tests / 270 suites + 58 tests / 12 suites passed; new suite 10/10 (RED 8 failed before the fix); 4 files: TranscriptRowMotion.swift, ConversationView.swift, TranscriptRowStack.swift, Tests/AgentViewKitTests/Thread/TranscriptUnphasedMotionTests.swift
    - next: IntegrationTests run after coordinator approval; then /review
  timestamp: 2026-11-29T14:03:23.103580+00:00
- actor: claude-code
  id: 01m8ktqws8cqesb8q8xwza8ndf
  text: |-
    ### review — clean
    - evidence: review sha e61aaf4b~1..e61aaf4b — 0 findings, 0 confirmed, 0 refuted (7 attempted, 0 failed). No prior review findings sections.
    - next: none. The card is in done.
  timestamp: 2026-11-29T14:18:30.056965+00:00
- actor: claude-code
  id: 01m8ktreny8bdj2qjzwsr44fgb
  text: |-
    ### test — green
    - evidence: on merged main 37961355: swift test 2174 tests / 271 suites + 58 / 12 passed; swift test --package-path IntegrationTests --filter 'Conversation|Thread|Transcript|Scroll' 175 tests / 49 suites passed.
    - next: none. The IntegrationTests item of the card is met.
  timestamp: 2026-11-29T14:18:48.382042+00:00
position_column: done
position_ordinal: ffffffffca80
title: Rows mount editors in a flick when SwiftUI reports no live scroll phase
---
## What
The rows of the thread take their static form only when `onScrollPhaseChange` reports a live phase (`Sources/AgentViewKit/Thread/ConversationView.swift` `noteScrollPhase(_:)`, `Sources/AgentViewKit/Thread/TranscriptRowMotion.swift` `TranscriptMotionState.note(_:)`). If SwiftUI does not report `.interacting` for a flick, `motion.isLiveMoving` stays `false`, the rows that come into view are real, and each row mounts its EditorKit editors while the content moves.

Evidence (real-scroll trace of main 67cd3205, 2026-11-29 04:58, load average 6.8, scratchpad `ab-rest-r2.json`):
- The driver sent 7 flicks, the same as in each other run. The list recorded `phase-interacting` 6 times, not 7, and the path was 28373 points, not 20641.
- In the momentum of the first flick (0.25 s to 1.3 s), 31 editors mounted and 20 unmounted (`editorIn`/`editorOut` counters). One frame took 60.3 ms. The run used 2484 ms of main-thread time, against 1164-1784 ms for runs with all 7 phases.
- Runs with all 7 phases mount 2 editors after the start.

Approach: find the condition that makes SwiftUI skip the live phase (for example, a flick that starts while the phase is `.animating` after a settle or a return to the bottom). Then make the motion state treat that flick as a live motion, in SwiftUI (no AppKit, user rule), with no change to the other paths of `TranscriptMotionState`.

## Condition (found 2026-11-29)
- The content offset changes on consecutive frames while the scroll phase stays `.idle`. In the bad run the virtual stack mounted rows along the path of the first flick, so SwiftUI gave the scroll geometry on each frame, but it gave no live phase (no `.interacting`, and no `.decelerating`, because that phase makes the rows static).
- The leading cause is the first flick in the first frame of the window, while the list applies its first scroll to the bottom. That cause is not proven: the trace file of the bad run was written over, and the real screen is not available.
- Fix: a free step is an offset change with an idle phase, the same content size, container size and insets, and no write of the list to its scroll position since the last offset change (`TranscriptUnphasedScroll`). A free step in the frame after a free step starts a live motion with no phase (`TranscriptMotionState.noteUnphasedMotion()`). The first frame with no free step ends it (`endUnphasedMotion()`), and the next frame brings the rows to rest (`endMotion()`).

## Acceptance Criteria
- [x] The condition that makes the list miss the live phase is found and written in the card.
- [x] In that condition, the rows that come into view while the content moves show their static form, and mount no editor until rest.
- [x] A flick with a normal phase sequence keeps the current behavior (the existing tests stay green).

## Tests
- [x] A unit test of `TranscriptMotionState` in `Tests/AgentViewKitTests/` that feeds the phase sequence of the condition and requires `isLiveMoving` (RED before the fix, GREEN after).
- [x] If the condition needs a real list, a hosted test in `IntegrationTests/Tests/IntegrationTests/` that drives the flick and requires no editor mount in the motion (no sleep, poll or clock). The test of the real list is in the unit target: `TranscriptUnphasedMotionMountTests` moves the clip view of a `MovingThread` (off-screen window, never ordered in) with no live notice and one `ManualFrames` frame between steps.
- [ ] `swift test` and `swift test --package-path IntegrationTests` pass. (`swift test` passes. The IntegrationTests run waits for the approval of the screen coordinator.)

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #perf