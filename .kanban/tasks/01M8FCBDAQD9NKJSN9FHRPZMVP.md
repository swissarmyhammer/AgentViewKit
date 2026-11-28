---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8hq7xq886ndymtzpccbqv2y
  text: 'Research: no hosted test on main does a press and drag on the static text with no mouse move before it. The test aDragAfterAMouseMoveIntoAWaitingRowSelectsAndCopiesTheText moves the mouse first (hover mount of ^y4ym5m4). I added aDragOnTheStaticTextOfAWaitingRowSelectsTheText to TranscriptWaitingRowClickPointerHostedTests: show the waiting row, order the window in, sendDrag from the row center 60 pt to the right, then read the selection of the text view that mounts.'
  timestamp: 2026-11-28T18:38:52.136150+00:00
- actor: claude-code
  id: 01m8hqbs22hccqrt4ze1twxwy5
  text: |-
    ### implement — stuck
    - evidence: RED. New hosted test aDragOnTheStaticTextOfAWaitingRowSelectsTheText (IntegrationTests/Tests/IntegrationTests/Thread/TranscriptWaitingRowClickPointerHostedTests.swift, not committed). Run: `swift test --package-path IntegrationTests --filter TranscriptWaitingRowClickPointerHostedTests` after `swift package update EditorKit` (EditorKit b10d886f), main c0d35fff: 4 tests, 3 pass, 1 fails: "Expectation failed: !selected.isEmpty". The press makes the row real (the text view is found), but the same drag selects no text. Thus the bug of this card is real on main.
    - blocker: No SwiftUI-only fix in AgentViewKit is available with the EditorKit API of today.
      1. EditorKit has a hook that runs before the window gives a press to a view only for a right click or a Control-click (ContextMenuOpeningMonitor, `.commandContextMenu(willOpen:)`). It ignores a plain left press. No public API makes a left press mount the editor and lay out the window before dispatch.
      2. EditorModel has no public API that starts or extends a selection at a point (`selection` is `public private(set)`; only `collapseSelection()` and `dispatch(_:)`). A selection from a SwiftUI DragGesture in AgentViewKit must map points to text through the geometry of the editor (insets, row map, rendered Markdown blocks). That copies the mouse selection of EditorKit, which the rules forbid.
    - proposal (needs a person, EditorKit repo): add an EditorKit modifier, as the `willOpen` hook of `.commandContextMenu`, that runs a hook for a left mouse-down before the window dispatches it (same local monitor) and lays the window out, so the mouse-down reaches the NSTextView that the hook mounts. Then StaticEditorSlot / TranscriptStillInteraction calls noteInteraction() from that hook, and the new hosted test goes GREEN.
    - next: a person approves the EditorKit change (or another path); then implement GREEN here. The RED test stays in this worktree only (a committed red or disabled test breaks the suite).
  timestamp: 2026-11-28T18:40:58.434247+00:00
- actor: claude-code
  id: 01m8hqccn9tt8wqsz2vhskmekb
  text: 'Blocked on EditorKit: sent the request to editorkit-8f (2026-11-28): a left-press hook that runs before the window dispatches the mouse-down (like the right-click willOpen site), or an API to start a mouse selection at a point. AVK wires it when EK lands it; the RED hosted test `aDragOnTheStaticTextOfAWaitingRowSelectsTheText` stays uncommitted in worktree agent-adc7be7947fea641a until then.'
  timestamp: 2026-11-28T18:41:18.505126+00:00
- actor: claude-code
  id: 01m8hwc2611hq26q98k137aewy
  text: |-
    ### implement — changed
    - evidence: 065d76a0 test (RED: 1 of 4 failed, "!selected.isEmpty"); eb4dd3b7 fix, Sources/AgentViewKit/Content/StaticEditorSlot.swift: TranscriptStillInteraction puts `Color.clear.onPressWillBegin(perform: noteInteraction)` behind the still view of a waiting row (EditorKit 0feadbcc, EK card ^90k4sbg), and the old DragGesture press path is removed. The accessibility press and focus and the right click willOpen site stay. TranscriptFlatRow uses the same modifier.
    - tests: root `swift test` once: 2156 tests in 267 suites and 58 tests in 12 suites passed, 0 issues, no warnings in project code. Hosted `swift test --package-path IntegrationTests --filter TranscriptWaitingRowClickPointerHostedTests`: 4 of 4 passed (GREEN), with the new aDragOnTheStaticTextOfAWaitingRowSelectsTheText.
    - next: /review.
  timestamp: 2026-11-28T20:08:30.657894+00:00
- actor: claude-code
  id: 01m8hwqg3f5y6p8trmmgd09xpk
  text: |-
    ### review — clean
    - evidence: review sha da40ffcf..eb4dd3b7 (065d76a0 + eb4dd3b7); 2 files reviewed (TranscriptWaitingRowClickPointerHostedTests.swift, StaticEditorSlot.swift); counts findings 0, confirmed 0, refuted 0; 7 validators attempted, 0 failed.
    - next: none. The card moved to done.
  timestamp: 2026-11-28T20:14:45.359514+00:00
position_column: done
position_ordinal: ffffffffc880
title: 'Static rows at rest: check and fix the drag selection that starts on static text'
---
From ^7625j1b (2026-11-27). A row that came into the list in a live motion now keeps its static form at rest, until an interaction. A press on its static text makes the row real (StaticEditorSlot, DragGesture of minimum distance 0). The mouse-down of that press went to the SwiftUI still view, before the EditorKit text view was in the view tree. Thus that same drag probably selects no text, and the user must press and drag again. Before ^7625j1b, the queue made the rows real within a few frames at rest, so a later drag reached the editor.

## What
- [ ] A hosted test (IntegrationTests, a `PointerHostedTests` suite, as TranscriptWaitingRowClickPointerHostedTests) that presses on the static text of a waiting row, drags over the text, and releases. It reads the selection of the editor after the drag.
- [ ] If the test shows no selection: find a SwiftUI or EditorKit path that gives the drag to the new editor (for example, an EditorKit API that starts a selection at a point of the text, which the slot calls from its gesture). No AppKit rewrite.

## Acceptance Criteria
- [ ] One press and drag on the static text of a row at rest selects the text under the drag.

## Workflow
- Use `/tdd`. #perf