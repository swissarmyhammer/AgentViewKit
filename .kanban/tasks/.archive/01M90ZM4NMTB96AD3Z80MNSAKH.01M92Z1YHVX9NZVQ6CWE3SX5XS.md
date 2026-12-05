---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xttvytvqtyx1rw84v68bz
  text: |-
    Research:
    - A unit test can link an elicitation to a tool call with `SessionModel.preview(transcript: [.toolCall(...)], pendingElicitations: [...])`. The preview id of the first transcript item is "preview-0". An elicitation with `.session(ElicitationSessionScope(sessionId: SessionModel.previewSessionId, toolCallId: "preview-0"))` links to that entry.
    - A unit test can make a live child of an `agents` call with `ScriptedSession.sendAgentToolCall(_:child:)` and `announceChild(_:startedBy:)` (AgentViewKitTestSupport). These wait on an event, not on a clock.
    - No gallery fixture (states-tool-call, statuses, thread) shows a waiting call, a child link or a server status. Thus the images of these galleries possibly do not change. A window run must confirm this.
    - A static row with a server status keeps its real views (`TranscriptStaticRow`), and the height rules skip a call with a linked elicitation or a child. Thus the flat-row pictures do not show these parts.
  timestamp: 2026-12-05T11:01:08.606726+00:00
position_column: doing
position_ordinal: '8480'
title: 'Tool call row: the buttons and the state indicators show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. A state indicator shows only its symbol. The title or the state text is the tooltip (`.help`) and the accessibility label.

## What

Files: `Sources/AgentViewKit/Items/ToolCallView.swift` and `Sources/AgentViewKit/Items/StatusCaption.swift`.

Current look: the header of a tool call row already shows the status of the call as a symbol alone at the trailing edge (`ToolCallHeaderLabel.statusGlyph`, a `ToolStatusImage`). That is the look to agree with. These parts of the row still show a symbol and a text:

- [ ] `ToolCallWaitingStatus.answerButton(session:)`: the "Waiting for your answer" `EditorToolbarButton` gets `.editorButtonCaptions(.hidden)`. Keep `ToolCallView.waitingIdentifier(for:)` and the hint "Shows the question".
- [ ] `ToolCallWaitingStatus.body`: the state "Waiting for <host>" (a `Label` with `ToolCallView.urlWaitingSymbol`) shows only the symbol. The text is its `.help` text and stays its accessibility label. Keep `ToolCallView.waitingIdentifier(for:)`.
- [ ] `ToolCallChildLink.body`: the "Open session" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `ToolCallChildLink.identifier(for:)` and the hint (the title of the child session).
- [ ] `ToolCallHeader.body`: the status of the MCP server of the call (`connectionState`, shown as `StatusCaption(status: EditorStatus(status), identifier: ConnectionRow.statusIdentifier(for:))`) shows only the symbol of the status, in its tone, with the live effect. The label of the status is the accessibility label, and `status.detail ?? status.label` is the `.help` text. `StatusCaption` shows EditorKit's `EditorStatusLabel`, which always shows the text, so give `StatusCaption` an icon-only form (for example a parameter) that shows `EditorSymbolImage(systemName: status.systemImage, tone: status.tone, isLive: status.isLive)`. Do not change the look of the other users of `StatusCaption` in this card: the send state of `UserMessageView` (another card covers it), the exit label of `OutputExitLabel` (another card covers it), and `ConnectionRow`. If another card already added the icon-only form, use it.
- [ ] Not sure, ask the user before you do this subtask: `BackgroundRunCaption` ("Running in the background") and the "Finished" text of `ToolCallChildLink` are states that show a text and no symbol. The rule of the user names "icon+text", and these have no icon. A possible change is a symbol for each state with the text as the tooltip. Also not sure: `ToolCallTerminalLabel` ("Terminal <id>" with a symbol); the id is data, so this card leaves it as it is.

## Acceptance Criteria

- [ ] A tool call row with a linked pending elicitation shows a button with only the question symbol. Its accessibility label is "Waiting for your answer".
- [ ] A tool call row whose URL flow goes on shows only the waiting symbol. Its accessibility label is "Waiting for <host>".
- [ ] An `agents` tool call with a live child session shows a button with only the disclosure symbol. Its accessibility label is "Open session".
- [ ] A tool call with a connection state shows only the status symbol of the server, and the label of the status is its accessibility label.
- [ ] The send state under a user message and the exit label of an output do not change in this card.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Items/ToolCallIconOnlyTests.swift`: lay out a `ToolCallView` of an entry with a linked pending elicitation, in a session model in the environment (`\.sessionModel`), with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `ToolCallView.waitingIdentifier(for:)` has the same width as the frame of a reference `EditorToolbarButton` with the same symbol and `.editorButtonCaptions(.hidden)`, and its accessibility label is "Waiting for your answer". This fails before the change.
- [ ] The same file: a `ToolCallChildLink` of an `agents` call with a live child and an `\.openSession` action: the frame of `ToolCallChildLink.identifier(for:)` has the icon-only width, and the label is "Open session".
- [ ] The same file: a `ToolCallView` with a `\.toolCallConnectionState` that gives a status: the element `ConnectionRow.statusIdentifier(for:)` has the label of the status, and its frame has the width of the symbol alone (compare with an `EditorSymbolImage` of the same symbol).
- [ ] `Tests/AgentViewKitTests/Items/ToolCallHeaderTests.swift` and `Tests/AgentViewKitTests/Connections/ConnectionRowTests.swift` stay green. No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images `states-tool-call`, `statuses` and `thread` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`) where they change, and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first. Run `swift test --filter ToolCall`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.