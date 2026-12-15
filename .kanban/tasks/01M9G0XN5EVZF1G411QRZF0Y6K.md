---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9gfv64hsew6e60f6ppwv729
  text: |-
    Lane "jump" picked up the jump sheet, the AgentRowList Space check and the popover list (not the demo Settings sheet, not paste).
    Research:
    - The Jump to Session sheet content is `SessionJumpList` only. EditorKit `.cancelCommand` titles the command "Cancel", so Close Jump List needs its own `edit.cancel` definition (as Cancel Request of an elicitation card does).
    - AgentRowList `.click` rows use `.focusable(interactions: .activate)` with `.onTapGesture`; `.doubleClick` rows use `.focusable()`. The open command `agentRowList.open` has Return (CUA, Vim), Command-O and Command-Down Arrow; no Space. Whether SwiftUI runs the tap on Space outside the keymap needs a hosted run (no router, focused row, Space).
  timestamp: 2026-12-10T17:26:02.129562+00:00
- actor: claude-code
  id: 01m9gfwgp5djwdh8xv691q52ma
  text: 'Lane "buttons" does the paste and demo settings parts only (the jump list, row list and popover parts are other lanes). Plan: Paste as Attachment (`agent.pasteAttachment`, ⌘V at the composer scope, available while the pasteboard holds an image or file URLs) replaces `.onPasteCommand`; with no image and no file URL the command is not available, and ⌘V goes on to the paste of the editor. Demo settings sheet: `.commandKeyRouting()` and a scope on the sheet, Close Settings (`demo.closeSettings`) with ⌘W, Return as the default action of the sheet scope, and Esc, in one mount at the sheet scope; Done becomes the button of the command.'
  timestamp: 2026-12-10T17:26:45.701161+00:00
- actor: claude-code
  id: 01m9ggkbh5tpgc4780c6kprgc4
  text: |-
    Popovers, listed as AppKit behavior (no change, as the card asks):
    - StatusBarItems.swift `ContextUseAnchor`: `.popover(isPresented:arrowEdge:)` shows `ContextUsagePopover`. Show Context Use (`agent.showContextUse`) opens it (a click and the press action run the command). Esc and a click outside close it: that is the own behavior of `NSPopover` (`.transient`), and the binding `popoverDidChange(false)` writes the presenter back. No kit key handler reads Esc. A command for Esc would need a scope, a key router and a Cancel registration in the popover window, to repeat what AppKit already does; no command can own it more cleanly.
    - Demo GalleryColumns.swift: `.popover(isPresented: $showsLookControls)` of the Look toolbar button. The same AppKit close on Esc and on a click outside. Demo file, out of this lane.
  timestamp: 2026-12-10T17:39:14.085789+00:00
- actor: claude-code
  id: 01m9gjqcvzhw4ycezrgjgdyw1r
  text: |-
    ### implement — changed (paste and demo settings parts only)
    - evidence: commit d53e6a0b. `.onPasteCommand` is gone (and the NSItemProvider load with its two hosted tests and `ImageError.noImageData`); Paste as Attachment (agent.pasteAttachment, ⌘V) at the composer scope reads the pasteboard of `\.pasteboard` when it is an NSPasteboard. Demo settings sheet: `.settingsSheetCommands(close:)` gives router, scope and Close Settings (Return default action in fields, Esc, ⌘W); Done is `EditorButton(command:)` with button title Done in a plain ToolbarItem. Hosted DemoCommandKeysHostedTests wait for a remote run.
    - not done here: the jump list, row list and popover parts (other lanes).
  timestamp: 2026-12-10T18:16:23.679899+00:00
- actor: claude-code
  id: 01m9gtx4chp5v56s8sch7mrd8z
  text: |-
    Row-list Space, from the joined hosted run: `spaceOpensNoRowWithNoHostSystemAndNoRouter` PASSED (both triggers), so `.focusable(interactions: .activate)` does not open a row on Space outside the keymap; `spaceOpensTheSelectedRow` FAILED (both triggers), so Space opens nothing today. Plan: bind Space (CUA only) to `agentRowList.open` at the list scope, as a secondary key beside Command-O and Command-Down Arrow. EditorKit main 9584cd07 adds Press (`control.press`, Space in CUA and Vim) through `bindPress` at the scope of each control; that scope is nearer to the focus than the list scope, so on a focused control in a row Press wins, and on a focused row (no control scope) Space reaches the open command: no fight. `.activate` stays: the evidence only shows it opens nothing on Space; the click and pointer tests (AgentRowListOpenPointerHostedTests, passed) ran with it, and no hosted evidence shows it does nothing useful for focus.
    Jump sheet: Esc after the edit failed because the sheet has no `nav.*` commands; see the comment on ^a5z7k8t.
  timestamp: 2026-12-10T20:39:20.209010+00:00
- actor: claude-code
  id: 01m9gv7qxd0rqppkrgmb8z69sh
  text: |-
    ### implement — changed
    - evidence: 8 files (uncommitted, branch integ-keys-1) — Sources/AgentViewKit/Sessions/SessionJumpListCommands.swift, Sources/AgentViewKit/Sessions/SessionJumpList.swift, Sources/AgentViewKit/Lists/AgentRowListCommands.swift, Sources/AgentViewKit/Lists/AgentRowList.swift, Tests/AgentViewKitTests/Sessions/SessionJumpListCommandsTests.swift, Tests/AgentViewKitTests/Lists/AgentRowListKeysTests.swift, README.md, ARCHITECTURE.md. RED: `swift test --filter 'SessionJumpListCommandsTests|AgentRowListKeysTests'` 2 issues (cancelEditInTheFilterFieldHasADrillOut, spaceOpensTheRow). GREEN: same filter 23 tests passed; wider filter (AgentRowList|SessionJump|KeyConflict|Keymap|ScopedNavigation|SessionList|AgentThreadView) 76 tests in 12 suites passed; `swift build --build-tests --package-path IntegrationTests` complete. Only warning: SwiftPM "missing creator for mutated node" on the mlx-swift_Cmlx bundle (build system, present before the change).
    - jump list: the list registers the EditorKit `nav.*` commands at its scope (layer = list), after Close Jump List and Go to Session; the target keeps one NavModeController for each system (`useNavigation(of:)`); deregister removes them.
    - row list: Space (CUA) is a secondary key of `agentRowList.open`; comment states why it does not fight EditorKit Press (`control.press` binds at the nearer control scope). `.activate` stays (no hosted evidence that it does nothing useful).
    - hosted, why they pass: `escapeAfterTheEditEndsRunsCloseJumpList` — first Esc is Cancel Edit at the field scope, whose `nav.drillOut` now resolves at the list and moves the first responder out of the text view to the list; `hasOpenEdit` is then false for a focused list, the second Esc resolves at the list where Close Jump List is the first Esc binding (unit `escapeAtTheListIsCloseJumpList`), so `closes == [true]`. `spaceOpensTheSelectedRow` (.click, .doubleClick) — the router performs Space at the focused row like Return (`returnOpensTheSelectedRow` passed in the same run); Space now resolves to `agentRowList.open` at the list scope (unit `spaceOpensTheRow`), which opens row 1.
    - next: hosted run of SessionJumpListKeysHostedTests and AgentRowListOpenHostedTests, then /review.
  timestamp: 2026-12-10T20:45:07.885841+00:00
position_column: done
position_ordinal: ffffffffffb380
title: Sheets and popovers close through a command; Paste Image and the row-list Space go through the keymap
---
Key review 2026-12-10, HARD-CODED rows.
- The Jump to Session sheet (AgentThreadView.swift:513) has no `.commandKeyRouting()`, no scope and no Cancel. Add the router and a scope, and Close Jump List (`edit.cancel` at the sheet scope, Esc).
- The demo Settings sheet (ACPTabView.swift:137, ACPSettingsSheet.swift:67-69): Done is a `ToolbarItem(placement: .confirmationAction)`, which on macOS gives it the system Return shortcut with no command. Add Close Settings (`demo.closeSettings`): Return and Esc through the keymap, and ⌘W.
- Command-V of an image (AttachmentChips.swift:312, `.onPasteCommand(of: [.image])`): Paste as Attachment (`agent.pasteAttachment`), available when the pasteboard holds an image or a file URL, bound to ⌘V at the composer scope. HIG 3.3 also asks for file URLs on paste.
- AgentRowList.swift:1024: `.focusable(interactions: .activate)` with a tap: check whether Space opens a row outside the keymap. If it does, bind Return and Space to the list's open command, and drop `.activate`.
- Popovers (StatusBarItems.swift:193 context use; demo GalleryColumns.swift:58): Esc-to-close is AppKit's own popover behavior. List it with that reason; no change, unless a command can own it cleanly.
#keys #commands