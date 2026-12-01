---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sskfmvzdcwgmcc1xkk15hq
  text: 'Research: `TranscriptStillInteraction` (Sources/AgentViewKit/Content/StaticEditorSlot.swift) is the only view with both `.onPressWillBegin(perform:)` and `.commandContextMenu(...)` (grep of Sources). `AgentItemScope` and `AgentCodeBlockScope` have a context menu only. The menu site stands only when the environment has a command system (`agentCommandSystem`). EditorKit doc: above every `.commandScope` the `pressWillBegin:` hook still runs with no menu, but AVK makes no menu site when no command system exists, so the press hook must stay as `.onPressWillBegin` in that case. `PressWillBeginSiteView` is internal in EditorKit; the test finds it by its class name. The existing plain-press mount test is hosted (IntegrationTests TranscriptWaitingRowClickPointerHostedTests); the right-click tests are window-less (TranscriptHoverAtRestTests, `openContextMenuAtCenter`).'
  timestamp: 2026-12-01T21:54:03.547262+00:00
- actor: claude-code
  id: 01m8st16ycjxrf8wabmvvn8ztx
  text: |-
    ### implement — changed
    - RED: new test `TranscriptHoverAtRestTests/aFlatRowThatWaitsHasOneSiteView` failed with `pressSiteCount → 2`. GREEN after the change: suite 10/10 pass.
    - Change: `TranscriptStillInteraction` has one background `interactionSite`. In a command system it is `.commandContextMenu(system, unavailable: .agentItem, willOpen: noteInteraction, pressWillBegin: noteInteraction)`; outside one it is `.onPressWillBegin(perform: noteInteraction)`. No other view in Sources has both modifiers.
    - Test helper: `StaticRowHost.pressSiteCount` counts `CommandContextMenuSiteView` and the internal EditorKit `PressWillBeginSiteView` (found by its class name).
    - Evidence: commit 9dcff8dd; `swift test` 2352 tests / 293 suites + 58 tests / 12 suites passed, 0 Swift warnings; `swift build --build-tests --package-path IntegrationTests` complete (EditorKit 8d646e31 there, which is f4df39d8 plus one kanban commit). EditorKit f4df39d8 caused no compile error and no test failure in AVK.
    - The plain-press mount test is hosted (TranscriptWaitingRowClickPointerHostedTests); it compiles but was not run (no hosted runs in this step).
    - next: review
  timestamp: 2026-12-01T22:01:33.388655+00:00
- actor: claude-code
  id: 01m8sta951cmz5brk07nsvhkjq
  text: |-
    ### review — clean
    - evidence: review sha 9dcff8dd~1..9dcff8dd; 0 findings (3 files reviewed, 7 validator runs, 0 failed). Full swift test on main d5c0a6f4 with EditorKit 8d646e31 (f4df39d8 + a kanban commit) is green: 2352 + 58. IntegrationTests compile. The hosted plain-press test runs in CI.
    - next: done. The user said: do not wait for CI.
  timestamp: 2026-12-01T22:06:30.561655+00:00
position_column: done
position_ordinal: ffffffffe880
title: One site view for the press hook and the context menu of a still row (EditorKit pressWillBegin:)
---
## What
EditorKit main f4df39d8 has ^evkee9r: `.commandContextMenu(_:mode:unavailable:willOpen:pressWillBegin:)` (and the `segment:` form). A view with a context menu passes its press hook to the menu as `pressWillBegin:`, so the menu and the hook share one site view behind the view in place of two (EditorKit `Sources/EditorCommandsUI/EditorCommandsUI.docc/EditorCommandsUI.md`, the `onPressWillBegin(perform:)` paragraph). editorkit-8f asks AVK to merge the two backgrounds in `Sources/AgentViewKit/Content/StaticEditorSlot.swift` (`TranscriptStillInteraction`).

Update the EditorKit pin to f4df39d8 or later, find where a still row has both `.onPressWillBegin(perform:)` and `.commandContextMenu(...)`, and pass the press hook to the menu as `pressWillBegin:` so one site view remains. Behavior must not change: a plain press mounts the real editor (^y4ym5m4 behavior), a right-click or Control-click opens the menu and does not mount.

## Acceptance Criteria
- [x] A still row with a context menu has one site view behind it, not two.
- [x] A plain press still mounts the real view; a right-click still opens the menu without a mount. (The hosted plain-press test runs in CI.)
- [x] AVK builds and tests green against EditorKit f4df39d8.

## Tests
- [x] A window-less test that counts the site views (`CommandContextMenuSiteView` / the press site) behind a still row: one. RED first.
- [x] The existing tests of the press mount and the context menu of a still row stay green.
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #thread

## Review Findings (2026-12-01 16:05)

> Scope: `review sha 9dcff8dd~1..9dcff8dd` — reviewed the diffs only — lines this change added or modified. 3 file(s) reviewed, 0 not reviewed.

review — clean