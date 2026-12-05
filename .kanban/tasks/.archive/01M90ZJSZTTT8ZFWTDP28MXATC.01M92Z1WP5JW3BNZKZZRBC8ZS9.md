---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xpk0618r467y1trdwt003
  text: 'Research: the three buttons (terminal link, Send, switch to auto) are EditorButtons in PermissionView.swift. Other kit views hide captions with `.editorButtonCaptions(.hidden)` on one button (for example CodeBlockView, SessionListView). The unit test uses ScriptedSession (in-memory transport, as TranscriptEntryLookupTests does) and ControlProbe.host. The hosted tests in PermissionViewHostedTests read the label of the terminal link and of the switch-to-auto button; with hidden captions the label stays the title, so they need no change. The option buttons subtask says "Not sure, ask the user": this pass does not do it.'
  timestamp: 2026-12-05T10:58:49.478156+00:00
position_column: doing
position_ordinal: '8280'
title: 'Permission card: the buttons show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. The title is the tooltip (`.help`) and the accessibility label.

## What

File: `Sources/AgentViewKit/HumanInTheLoop/PermissionView.swift`, type `PermissionView`.

Current look (gallery images `screens/request-deck-light.png`, `permission-card` and `states-permission` of `HostedSnapshotTests`, `request-deck-bar` of `GlassSnapshotTests`): the card shows "Allow", "Always Allow" and "Reject", each with an icon and a caption. The other buttons of the card also show an icon and a caption. The Previous and the Next button of the deck header (`DeckHeader` in `Sources/AgentViewKit/HumanInTheLoop/RequestDeck.swift`) already show only their icon; that file needs no change.

- [ ] `PermissionView.terminalLink(to:)`: the "Show Terminal" / "Hide Terminal" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `PermissionView.terminalLinkIdentifier`.
- [ ] `PermissionView.commentRow(for:)`: the "Send" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `PermissionView.commentSubmitIdentifier`.
- [ ] `PermissionView.switchToAutoButton(for:)`: the "Allow and Switch to Auto Mode" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `PermissionView.switchToAutoIdentifier`.
- [ ] Not sure, ask the user before you do this subtask: `PermissionView.optionButton(for:)`, the button of each ACP option (`option.name`, with the symbol of `PermissionView.optionSymbol(for:)`). It is a button with an icon and a caption, so the rule applies. The reasons of the doubt: the agent gives the name of each option, and the symbol comes only from the kind of the option, so two options of one kind (for example two "allow always" options with different scopes) show the same icon and the user can tell them apart only by the tooltip; and an option of a kind that the kit does not know has only a general symbol. An answer to a permission request is a decision with an effect on the machine of the user. If the user says yes, put `.editorButtonCaptions(.hidden)` on the `HStack` of `PermissionView.optionButtons(for:)` and keep `PermissionView.optionIdentifier(for:)`.
- [ ] Update the doc comments of the changed functions.

One `.editorButtonCaptions(.hidden)` on the card body does all buttons at one time. Use it only if the user says yes to the option buttons; else put it on each button of the first three subtasks.

## Acceptance Criteria

- [ ] In a card with room for all captions, each changed button shows only its icon: its frame has the width of an icon-only button in the action look.
- [ ] Each changed button has its title as its accessibility label, and keeps its identifier.
- [ ] The title of the Show Terminal button still changes to "Hide Terminal" in the label and the tooltip while the terminal shows.
- [ ] A press on each button does what it did before.

## Tests

- [ ] New file `Tests/AgentViewKitTests/HumanInTheLoop/PermissionViewIconOnlyTests.swift`: lay out a `PermissionView` of a pending permission request with a command subject that has a terminal (use the fixtures that `Tests/AgentViewKitTests/HumanInTheLoop/RequestDeckFocusTests.swift` and `PermissionPresentationTests.swift` use) with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `PermissionView.terminalLinkIdentifier` has the same width as the frame of a reference `EditorButton` with the same symbol, `look: .action` and `.editorButtonCaptions(.hidden)`. This fails before the change.
- [ ] The same file: the accessibility label of the terminal link is "Show Terminal".
- [ ] The same file: the same two checks for `PermissionView.switchToAutoIdentifier`, with a session whose config options have an auto mode (`PermissionPresentation.autoModeOption(in:)`).
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images `permission-card`, `states-permission`, `request-deck-bar` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`, `GlassSnapshotTests.swift`) and the `request-deck` review screen, and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first.
- [ ] Run `swift test --filter Permission` and `swift test --filter RequestDeck`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.