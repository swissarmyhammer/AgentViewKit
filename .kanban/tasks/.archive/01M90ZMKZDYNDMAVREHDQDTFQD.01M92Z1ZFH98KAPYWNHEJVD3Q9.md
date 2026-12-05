---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92yc611ts1f077cpb8jwdvr
  text: 'User decision (2026-12-05) for the exit label: a success shows only the green check symbol. A failure shows the error symbol and the exit code number only (for example "✕ 1"), not "Exit code 1". The full text ("Exit code N") is the help tag and the accessibility label. The subtask "ask the user first" for the exit label is now decided: do it this way.'
  timestamp: 2026-12-05T11:10:37.089733+00:00
position_column: todo
position_ordinal: '8780'
title: 'Terminal and command output: the Show All button and the run state show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. A state indicator shows only its symbol. The title or the state text is the tooltip (`.help`) and the accessibility label.

## What

Current look (gallery images `terminal-light.png` and `command-output-light.png` of `HostedSnapshotTests`, and `screens/thread-light.png`): the footer of a terminal shows a check symbol and "Exit code 0", at the leading edge under the output. A terminal that runs shows a spinner and the text "Running". An output that is cut shows a button "Show all N lines" with an icon and a caption. The Copy button of `CommandOutputView` already shows only its icon.

- [ ] `Sources/AgentViewKit/Content/OutputChrome.swift`, `OutputCapRow.body`: the "Show all N lines" `EditorToolbarButton` gets `.editorButtonCaptions(.hidden)`. Keep the `showAllIdentifier` that the caller gives (`CommandOutputView.showAllIdentifier`, `TerminalView.showAllIdentifier`). The text "Showing the last N of M lines" stays: it is data. Update the doc comment of `OutputCapRow`.
- [ ] `Sources/AgentViewKit/Terminal/TerminalView.swift`, the `footer` property: a terminal that runs shows only the `EditorProgressView`. Remove the `Text` "Running". "Running" stays the label of the spinner (`TerminalView.progressIdentifier`) and becomes its `.help` text.
- [ ] Not sure, ask the user before you do this subtask: `OutputExitLabel` in `Sources/AgentViewKit/Content/OutputChrome.swift` (used by `TerminalView.footer` and `CommandOutputView.footer(exitCode:outcome:)`). It is a state symbol with a text, so the rule can apply: show only the symbol in the tone of the outcome, with the text ("Exit code 0", or the signal text) as the accessibility label and the `.help` text. The reason of the doubt: the text has data (the exit code number or the signal), and with only a symbol the user sees success or failure but reads the number only in the tooltip. If the user says yes: use the icon-only form of `StatusCaption` (`Sources/AgentViewKit/Items/StatusCaption.swift`; another card adds it for the tool call row; add it here if it is not there), keep `CommandOutputView.footerIdentifier` and `TerminalView.footerIdentifier`, and do not change the send state of `UserMessageView`.
- [ ] If the exit label changes: the height cache of the static rows measures it. Update `TranscriptRowMetrics.Atom.exitLabel` in `Sources/AgentViewKit/Thread/TranscriptRowMetrics.swift` (the `sizes()` function measures an `OutputExitLabel`) and its users in `Sources/AgentViewKit/Thread/TranscriptRowChrome.swift`, so the cached height of a terminal row and of a command output row agrees with the real row.

## Acceptance Criteria

- [ ] In an output with more rows than the limit, the Show All button shows only its icon, and its accessibility label is "Show all N lines".
- [ ] A terminal that runs shows a spinner and no text "Running". The spinner has the label "Running".
- [ ] If the user said yes to the exit label: the footer shows only the symbol, with "Exit code N" as its label and its help text, and the cached height of the row is equal to the height of the real row.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Content/OutputChromeIconOnlyTests.swift`: lay out an `OutputCapRow` with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of the Show All button has the same width as the frame of a reference `EditorToolbarButton` with `OutputCapRow.showAllSymbol` and `.editorButtonCaptions(.hidden)`, and its accessibility label is the title. This fails before the change, because the wide row shows the caption.
- [ ] The same file: lay out a `TerminalView` of a terminal entry with no exit status. `ControlProbe.labels(in:)` has "Running" on the spinner element, and the footer has no second text element.
- [ ] If the exit label changes: a test reads the frame of `CommandOutputView.footerIdentifier`: its width is the width of the symbol alone, and its label is "Exit code 0". The row height tests of `Tests/AgentViewKitTests/Thread` (for example `ToolCallOutputHiddenHeightTests.swift`) stay green.
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images `terminal`, `command-output` and `thread` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`), and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first. Run `swift test --filter Terminal` and `swift test --filter Output`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.