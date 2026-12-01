---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8rw33t33v4p9eatt0fvs3f4
  text: |-
    ## Step 1: reads of scroll state in a body or in a geometry action (AVK 8a124461)

    ConversationView.swift:
    - `ConversationView.body` / `list(count:placements:)`: no read of the scroll offset, the geometry, the position or the manager in the body. It reads `motion` (changes only at the start and the end of a motion), `isJumping`, `scrollSettle`, `isStarting`. Counter `ConversationLayout.listCounterKey`.
    - `ConversationScrollPositionBinding.body`: reads `ConversationScrollPosition.value` and the state `scrollViewWrite`. In a live motion, a write of the scroll view is held and evaluates no body (^9ync5h3, ^d0c0552). Counter `positionCounterKey`.
    - `TranscriptScrollOffsetRecord`: geometry transform on each step writes `TranscriptScrollOffset` and `TranscriptUnphasedScroll` (not observable). The action runs only on a free step. Counter `offsetCounterKey`.
    - `onScrollGeometryChange(TranscriptScrollInsets)`: action writes `scrollInsets.value` only when the insets change. Only `TranscriptRowWindow.body` reads it.
    - `onScrollGeometryChange(ConversationBottomGeometry)`: action only when near state, fit state, content height, part in view or bottom inset change. Not in a flick away from the bottom.
    - `onScrollTargetVisibilityChange` action (`noteVisible`): runs once for each change of the rows in view. It writes `anchors.visibleIDs` (tracked), `liveRows` (tracked, moves once each `slack + 1` rows), `rowHeights.rowsInView` (ignored), `isNearBottom` only when not nil.
    - `ConversationPill.body`: reads `anchors.isPinnedToBottom` (changes once when the flick leaves the bottom). `ConversationPillButton.body`: reads `newItemsSinceUnpinned`.
    - `ConversationFollowAnchor.body`: reads `isPinnedToBottom` and `anchorID` (changes once when the flick leaves the bottom).

    TranscriptRowStack.swift:
    - `TranscriptRowStack.body`: reads no scroll state (viewport record and offset are not observable). Counter `heightReadCounterKey`.
    - `TranscriptRowWindow.body`: reads `mountRequests` (changes only when a report needs a row that is not mounted) and `insets.value`. The geometry transform writes `TranscriptViewportRecord` (not observable); the action runs only when the rows to mount change. Counters `counterKey`, `reportCounterKey`.

    Row views (TranscriptRowElement.swift, TranscriptStaticRow.swift, TranscriptFlatRow.swift, LiveRowRange.swift):
    - No row body reads the offset, the geometry, the position or the manager. `TranscriptRowLiveness.body` reads `LiveRowRange` (moves each `slack + 1` rows). Per-row `onGeometryChange(size)` actions run only when a size changes.

    Outside ConversationView: `ThreadMinimapView.body` reads `anchors.visibleIDs` (`visibleRange(in:)`), so it evaluates at each change of the rows in view. It needs that read (it shows the rows in view). It is an opt-in modifier of the host, not part of ConversationView.

    ## Step 2: body counts over N live steps (40 pt each, 50-turn FlickTranscript, height cache, ManualFrames)

    Method: MovingThread.makeCached, startMoving, then N x `step(by: 40, isLive: true)`. Run A: no run loop pass. Run B: `settle()` after each step (one non-waiting run loop pass, so the visibility report runs). Temporary DEBUG probes counted the views with no counter (element, liveness, hit test, search mark, no-row, stack body, follow anchor) and the writes of visibleIDs, the moves of LiveRowRange and the visibility actions. The probes were removed after the run.

    Counts at N = 50 / 100 / 150 (same in run A and B unless noted):
    - ConversationView list body: 0 / 0 / 0
    - ConversationScrollPositionBinding body: 0 / 0 / 0
    - TranscriptScrollOffsetRecord action: 0 / 0 / 0
    - ConversationPill body: 1 / 1 / 1 (the one unpin at flick start)
    - ConversationPillButton body: 0 / 0 / 0
    - ConversationFollowAnchor body: 1 / 1 / 1 (the one unpin)
    - TranscriptRowStack body (height reads): 0 / 0 / 0
    - TranscriptRowWindow body: 4 / 7 / 13
    - TranscriptRowWindow report action: 8 / 14 / 26 (in 4 / 7 / 13 steps)
    - Rows made (TranscriptStaticRow body, TranscriptFlatRow body, TranscriptRowElement body, TranscriptRowsHitTest body, TranscriptNoRow body, each summed over rows): 4 / 7 / 13
    - ItemRow body (real rows): 0 / 0 / 0
    - TranscriptRowLiveness body: 0 / 0 / 0
    - TranscriptSearchRowMark body: 0 / 0 / 0
    - AgentCommandTarget plain text: 0 / 0 / 0
    - Layouts (not bodies): TranscriptFlatRowLayout 8 / 14 / 26; TranscriptStaticRowFrame 6 / 9 / 15 (run A), 29 / 32 / 38 (run B, most in the first steps)
    - Not bodies: visibility actions 6 / 12 / 21, writes of anchors.visibleIDs 6 / 12 / 21, moves of LiveRowRange 0 / 1 / 2

    ## Result
    No view body grows with N beyond the rows that the flick makes: each growing count is exactly one per row that the stack makes (13 rows in 150 steps), which is necessary work. A step that makes no row evaluates no body of the kit (also asserted by `TranscriptFlickWorkTests.aStepThatMountsNoRowRunsNoWorkOfTheList`). Thus step 3 has no view to fix: outcome no-change, as the card permits.

    Possible sources of the real-app `GraphHost.flushTransactions` cost that these counters do not show: the SwiftUI transactions of the actions that do run (one visibility action for each change of the rows in view, one window report action for each row to mount), the own scroll commit of SwiftUI, and views of the host (Testudo) or of `ThreadMinimapView` that read `anchors.visibleIDs`. A real-app trace with GO from testudoapp-4f must decide which one costs the time.
  timestamp: 2026-12-01T13:18:18.435535+00:00
- actor: claude-code
  id: 01m8rw39v6gv1zq5pt3b95ct4j
  text: |-
    ### implement — no-change
    - evidence: no file changed, no commit. Counts over N = 50 / 100 / 150 live steps (comment above): list 0/0/0, position binding 0/0/0, offset action 0/0/0, stack body 0/0/0, pill 1/1/1, follow anchor 1/1/1, window body 4/7/13 = rows made 4/7/13, each row view body = rows made. No view grows with N beyond the rows that the flick makes. No window run, no bench, no xctrace.
    - next: the real-app cost is outside the view bodies of the kit. A next card can measure the action transactions (visibility action 21 and window report 13 in 150 steps) and the host views that read `anchors.visibleIDs`, after a GO from testudoapp-4f.
  timestamp: 2026-12-01T13:18:24.614843+00:00
- actor: claude-code
  id: 01m8rw4n6edem78x99evhf3pye
  text: |-
    ### finish iteration 1 — no-change
    - implement: no-change — no view of the kit updates at a scroll step that makes no row (counts over N = 50/100/150 live steps on the card)
    - test: not run — no file changed
    - commit: none
    - next: review of the card result. The real-app `flushTransactions` cost is outside the kit view bodies: candidates are the transactions of the visibility action and the window report action, the SwiftUI scroll commit, and host views that read `anchors.visibleIDs`. A real-app trace (GO from testudoapp-4f) must decide.
  timestamp: 2026-12-01T13:19:09.006063+00:00
- actor: claude-code
  id: 01m8rw5de7he7yv2kpw8kfsbc4
  text: |-
    ### review — clean
    - evidence: task mode, no code diff (implement step was no-change; git status shows only .kanban changes), so the review engine had nothing to run on. Card checked against its criteria. AC 1: the Step 1 and Step 2 comment lists each view and its body count at N = 50 / 100 / 150. AC 2: no kit view grows with N beyond the rows that the flick makes (list 0/0/0, position binding 0/0/0, stack body 0/0/0, pill 1/1/1, follow anchor 1/1/1, window body 4/7/13 = rows made 4/7/13), thus no view needs a fix. AC 3: no code changed; main HEAD passed swift test 2291 + 58. Tests items do not apply (no fixed view); the note is next to them.
    - next: done. A new card can measure the action transactions and the host views that read `anchors.visibleIDs`, after a GO from testudoapp-4f.
  timestamp: 2026-12-01T13:19:33.831364+00:00
position_column: done
position_ordinal: ffffffffdb80
title: Find and cut the views that each scroll step makes SwiftUI update in ConversationView
---
## What
Follow-up of ^tkd007j. The real-app bench of Testudo (AVK 8a124461, EditorKit c3bb015c, 2026-12-01) shows that the largest cost left in a flick is the SwiftUI graph update after each scroll step: `GraphHost.flushTransactions` about 533 ms and `ScrollViewCommitMutation.apply` 186 ms over 7 flicks, with no kit frames below them. Traces: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/realapp-scroll/after-ek/` (`logs/ms-r3-top.txt`).

A possible cause: views in `Sources/AgentViewKit/Thread/ConversationView.swift` and the row views (`TranscriptRowElement.swift`, `TranscriptRowStack.swift`, `TranscriptStaticRow.swift`) that read the scroll offset, the scroll geometry or the rows in view (`onScrollGeometryChange`, `onGeometryChange`, `ScrollPosition`, `visibleIDs`, `ScrollAnchorManager` values) in a body. Each such read makes the view update at each scroll step.

Steps:
1. List each read of scroll offset, scroll geometry, `ScrollPosition` and `ScrollAnchorManager` state in a body or in a geometry action of the thread views, and what each read changes.
2. Count the body evaluations of each such view over N scroll steps at rest-free motion with the existing counters (`BodyEvaluationCounter`, see `Tests/AgentViewKitTests/Thread/TranscriptFlickWorkTests.swift`). A count that grows with N shows a view that each scroll step updates.
3. For each view whose count grows with N and that does not need to: move the read out of the body (for example into an `@ObservationIgnored` value or a geometry action that writes only on a change of a coarse value).

## Acceptance Criteria
- [x] A list on this card of each view that each scroll step updates, with its count over N steps.
- [x] For each view that does not need the update: its count over N steps does not grow with N.
- [x] The scroll behavior does not change: all existing tests pass.

## Tests
- [x] A test for each fixed view in `Tests/AgentViewKitTests/Thread/` that counts its body evaluations over N scroll steps and fails before the fix. (Does not apply: the measure found no view to fix, so there is no fixed view and no test to add.)
- [x] `swift test`: green. (No code changed. Main HEAD passed `swift test` with 2291 + 58 tests.)

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.
- No window run and no bench run without a START/GO from testudoapp-4f. The acceptance measure is the Testudo real-app runner. #scroll-perf