---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9hmjh42k79h9xbtntatqh9g
  text: |-
    EditorKit answer (editorkit-29, 2026-12-10):
    1. Reasoning header: it is a disclosure. Use `EditorDisclosure`, or `.expandCollapseCommands(isExpanded:)` (EditorKit ^g6vpeee) with the header as a Press control. Expand and Collapse are commands with →/←. No `.onTapGesture`. This needs no new EditorKit work: check that the pinned EditorKit has ^g6vpeee, and do it now.
    2. List row: the Mac standard is click = select (`.focusesScopeOnClick()`), open = double-click (`StandardChords.openClick` through `.commandClick(command:)`) or Return (the row's default action, `bindDefaultAction`). If the row must OPEN on a single click (sidebar navigation where selection is the action), EditorKit's new card adds `.runsDefaultActionOnClick()` on the scope: a plain click on the container (not on a nested control) runs the scope's default action, the same command as Return. Until that commit, keep the two row `.onTapGesture` exceptions.
    Decide for the row from its use: read what a single click does today, and what TestudoApp's session list wants (select or open). Do not change what a click does without a reason recorded here.
  timestamp: 2026-12-11T04:07:55.778666+00:00
- actor: claude-code
  id: 01m9hmjkdz5tef7qgg6p3nz933
  text: The EditorKit card for `.runsDefaultActionOnClick()` is ^zjkgxc4 (on EditorKit's board).
  timestamp: 2026-12-11T04:07:58.143267+00:00
- actor: claude-code
  id: 01m9hq6vf2rnfgg6cty0jxyg86
  text: |-
    EditorKit 03284162 (on EditorKit main) adds `.runsDefaultActionOnClick()` (EditorKit ^zjkgxc4). Pattern (EditorCommandsUI), for a row whose single click IS its action:
    ```swift
    AgentRow(item)
      .runsDefaultActionOnClick()
      .defaultActionCommand("agentRowList.open", title: "Open") { open(item) }
      .commandScope(segment: FocusSegment(kind: "agentRow", id: item.id))
    ```
    - A plain click that no nested control, gesture or nested `.commandScope` takes focuses the scope (cause `.click`), then runs THAT scope's `std.defaultAction` one time, the same command as Return and the palette. A click on a nested button runs only the button. With no default action, or with an unavailable one, the click only focuses. An enclosing scope's default action never runs. `bindDefaultAction(_:at:)` in the own mount also works.
    - No `.onTapGesture`, so remove the audit exceptions for these rows.
    - Reasoning header: `EditorDisclosure` or `.expandCollapseCommands(isExpanded:)`; its header is a Press control.
    - A plain list row (select on click, open on double-click/Return) keeps `.focusesScopeOnClick()` + `.commandClick` of the open command (`StandardChords.openClick`).
    Needs the EditorKit pin at 03284162 or newer. Do it in the same pin step as ^67yvwr4, ToggleField description and ^3nnej09 if they land close together.
  timestamp: 2026-12-11T04:53:58.882970+00:00
- actor: claude-code
  id: 01m9w2hmpw1yy81wddt5nwqaqk
  text: |-
    ### implement — stuck (not started on code)
    EditorKit `.runsDefaultActionOnClick()` runs the scope's `std.defaultAction`, and a view binds that only with `.defaultActionCommand(id,title,isActive){…}` or `registry.bindDefaultAction(definition, at:)` in the scope's mount. The three sites have their commands as contributions of their own scope (`OwnScopeCommandView` for `agent.toggleReasoning`; the row's `agentRowList.open` and the attachment select verb in their mounts), and `defaultActionCommand` registers a definition under the same id, which clashes with the contributed one (EditorKit gives a contribution clash). Needs a decision on the EditorKit side: a way to bind an already registered command as the default action from a view (for example `.defaultActionCommand(existing: id)`), or this card turns each row mount's registration into `bindDefaultAction` calls. The attachment plain click also needs a select command (`agent.selectFile`) that does not exist yet. Asked of the coordinator; nothing changed in the code.
  timestamp: 2026-12-15T05:24:31.068453+00:00
- actor: claude-code
  id: 01m9w458xwaj3mc616ysd122nn
  text: |-
    ### implement — changed
    - Pinned EditorKit 208aea89 (c4bce7b1). Used `.runsDefaultActionOnClick()` + `.defaultActionCommand(existing:)` at the row (`agentRowList.open`, `.click` lists), the reasoning header (`agent.toggleReasoning`, own thought scope only, via `clickRuns(_:inScopeOf:)`) and the attachment (new `agent.selectFile`, Select). Double click: `.commandClick` of `StandardChords.openClick` (open command in `.doubleClick` lists; new hidden `agentRowList.repeatClick` no-op in `.click` lists so the second click neither reopens the row nor takes the focus back from the opened item). Shift-Command-click now bound to `agent.extendFileSelection` as well (the old `TapGesture.modifiers(.shift)` took it). Removed the 3 onTapGesture + 2 TapGesture exceptions.
    - Behavior consequences: Return on a focused attachment now runs Select (default action); a click on a row of a `.click` list focuses the row before it opens (EditorKit rule), so a host that moves no focus leaves the row selected (test renamed); outside a command system / the static-row picture the header click toggles nothing (the chevron button still does).
    - Dead end: sniffing `NSApp.currentEvent.clickCount` to skip the second open flaked (stale mouse event in key tests); replaced by the repeat-click command.
    - Tests: unit (AgentRowListKeys, AgentFileSelectionCommands, KeyEntryPointAudit, Attachment commands) green; hosted 175 tests green (row open/pointer, attachment click/Shift-Command, reasoning header click, nested button click).
  timestamp: 2026-12-15T05:52:42.940504+00:00
position_column: done
position_ordinal: ffffffffffce80
title: 'Row, reasoning header and attachment: a plain click runs a command through EditorKit (remove 3 onTapGesture and 2 TapGesture audit exceptions)'
---
## Why
^r35tfdm left these click sites as KeyEntryPointAuditTests exceptions (kind `.pointer`):
- two `.onTapGesture` in Sources/AgentViewKit/Lists/AgentRowList.swift (the row: a double click opens; in a list that opens on a click, a click opens the row or selects a row that does not open);
- one `.onTapGesture` in Sources/AgentViewKit/Items/ReasoningView.swift (the reasoning header);
- two `TapGesture(` in Sources/AgentViewKit/Attachments/AttachmentView.swift (`pressGesture`: a plain click selects the attachment through `action(.select)`; a click with Shift or Command and another key extends or toggles through `tap(_:_:)`).
The row and the header hold buttons of their own, so they cannot be a `PressButton`. The attachment takes modifier clicks that a `PressButton` would take as its press. EditorKit's `.commandClick` refuses a plain click (`KeyChord.isPlainClick`). Their key paths are already commands (`agentRowList.open`, `agent.toggleReasoning`, `agent.addFileToSelection`, `agent.extendFileSelection`).
(The select click of a row in a double-click list was a `TapGesture` too; ^r35tfdm moved it to EditorKit `.focusesScopeOnClick()`.)

## Needs
An EditorKit way for a plain click on a container (with nested buttons that keep their own clicks) to run a command, for example `.commandClick(command:)` that takes a plain click, or `.runsDefaultActionOnClick()` (EditorKit card ^zjkgxc4). Asked of editorkit-29 on 2026-12-10.

## Do (after EditorKit)
- [ ] Pin EditorKit.
- [ ] Replace the three taps of the row and the header with the command form; the click runs the same command as the key.
- [ ] Replace the two `TapGesture` of AttachmentView with command forms: the plain click runs a select command, and a click with Shift or Command and another key runs `agent.extendFileSelection` or `agent.addFileToSelection`, as now.
- [ ] Remove the five exceptions from KeyEntryPointAuditTests.
- [ ] Hosted tests: a click on the row runs `agentRowList.open`; a click on the header runs `agent.toggleReasoning`; a click on an attachment selects it, and a Shift-Command-click extends; a click on a nested button runs only that button.
#commands #editorkit