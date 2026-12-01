---
assignees:
- claude-code
position_column: todo
position_ordinal: '80'
title: One site view for the press hook and the context menu of a still row (EditorKit pressWillBegin:)
---
## What
EditorKit main f4df39d8 has ^evkee9r: `.commandContextMenu(_:mode:unavailable:willOpen:pressWillBegin:)` (and the `segment:` form). A view with a context menu passes its press hook to the menu as `pressWillBegin:`, so the menu and the hook share one site view behind the view in place of two (EditorKit `Sources/EditorCommandsUI/EditorCommandsUI.docc/EditorCommandsUI.md`, the `onPressWillBegin(perform:)` paragraph). editorkit-8f asks AVK to merge the two backgrounds in `Sources/AgentViewKit/Content/StaticEditorSlot.swift` (`TranscriptStillInteraction`).

Update the EditorKit pin to f4df39d8 or later, find where a still row has both `.onPressWillBegin(perform:)` and `.commandContextMenu(...)`, and pass the press hook to the menu as `pressWillBegin:` so one site view remains. Behavior must not change: a plain press mounts the real editor (^y4ym5m4 behavior), a right-click or Control-click opens the menu and does not mount.

## Acceptance Criteria
- [ ] A still row with a context menu has one site view behind it, not two.
- [ ] A plain press still mounts the real view; a right-click still opens the menu without a mount.
- [ ] AVK builds and tests green against EditorKit f4df39d8.

## Tests
- [ ] A window-less test that counts the site views (`CommandContextMenuSiteView` / the press site) behind a still row: one. RED first.
- [ ] The existing tests of the press mount and the context menu of a still row stay green.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #thread