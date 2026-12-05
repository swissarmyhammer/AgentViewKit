---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9313qgmhzstr35zs8f7gcky
  text: |-
    Research (implement step):
    - The exit label of CommandOutputView and TerminalView is OutputExitLabel (a StatusCaption) in the footer. CommandOutputView builds the same text and symbol as TerminalView.ExitSummary.code(n), so the two views can use ExitSummary for one header form.
    - The flat row does not draw the header or the footer of a command output or a terminal: their chrome nodes have `line: nil`, so placeChrome returns nil and the row shows its real view. For these blocks, "the same layout" in the flat form is the layout tree of the height rule (TranscriptRowChrome with the exit atom). TranscriptRowNode and TranscriptFlatRow need no new chrome line for them.
    - CommandOutputView has no running state: a nil exit code also comes from a completed call with no exit code in its raw output. A progress mark for a nil exit code would spin for ever on such a call. The running status (progress mark) is therefore only in TerminalView, which knows that its command runs (no exit status).
    - The MCP server status of a tool call (ToolCallHeader) is a StatusCaption after the header control. It becomes a status symbol with the same identifier.
    - Hosted tests that read the changed identifiers: CommandOutputViewHostedTests (footerIdentifier label and value), TerminalViewHostedTests (footerIdentifier, progressIdentifier), ContentTileInsetHostedTests (footer frame below the output), ToolCallViewHostedTests (footerIdentifier present), SessionEntryRowsHostedTests (progressIdentifier).
  timestamp: 2026-12-05T11:58:25.812654+00:00
- actor: claude-code
  id: 01m9337mw2aeq3wrkgrmmte7bm
  text: |-
    Implementation landed on branch worktree-agent-a8fcc7d3a6aa2a036, commit c52bdde7.
    - CommandOutputView: the exit status (OutputExitLabel) is before the Copy button on the header line. The footer is gone.
    - TerminalView: the exit status or the progress mark (no "Running" text, "Running" is the help tag) is at the trailing edge of the header line, after the command and the folder. The footer is gone.
    - OutputExitLabel is the header form: EditorSymbolImage in the tone of the outcome, and the exit code of a failure only (ExitSummary.shownCode). A signal and an unknown exit show the symbol only, because they have no code. Label and help: the full text. Value: the outcome. Same identifiers.
    - MCP server status of a tool call: StatusSymbol (new shared view, which SendStateSymbol now uses too).
    - Height rule: OutputExitShape atom; the status is part of the header line of the command output and the terminal. The flat form does not draw these blocks (their chrome lines are nil), so TranscriptRowNode and TranscriptFlatRow need no change.
    - CommandOutputView has no running state (a nil exit code also means a completed call with no code), so it shows no progress mark for a nil code. The running status is in TerminalView only.
    - Gallery thread-status-symbols: 3 execute calls (exit 0, exit 1, in progress) and a terminal, tool calls expanded. Height 960.
    - Hosted test update: ContentTileInsetHostedTests (the footer frame tests now read the output bottom inset).
    - ARCHITECTURE.md: a stale line named StatusCaption as a chrome picture; now TranscriptMessageHeaderLine, MessageHeader, SendStateSymbol.
    - Not run (windowed, for the user): swift test --package-path IntegrationTests --filter "CommandOutput|Terminal|ContentTileInset|ToolCallView|SessionEntryRows", and the gallery.

    ### implement — changed
    - evidence: 14 files; OutputStatusPlacementTests 16 tests red then green; root swift test 2421 + 58 tests pass; IntegrationTests and ScreenshotTests build with no error.
    - next: review
  timestamp: 2026-12-05T12:35:31.330003+00:00
position_column: done
position_ordinal: ffffffffff80
title: 'Command output, terminal and MCP server status: an icon at the trailing edge of the header line'
---
User scope (2026-12-05, relayed by testudoapp-d2): every message status in the conversation view sits in ONE place, the trailing edge of the header line, as the status symbol of a tool call row (`ToolCallView.swift` `statusGlyph`, before the disclosure chevron), with the icon only. Commit f197ac8c did this for the Sent check of a user message (`SendStateSymbol`). User decision of 2026-12-05 for the exit code: a success shows only the check; a failure shows the error symbol and the number only ("✕ 1"); the full text is the help tag and the accessibility label.

Audit of the statuses that are not yet in that place (main f197ac8c):
- `Sources/AgentViewKit/Content/CommandOutputView.swift:255` (`footer(exitCode:outcome:)`): the exit label "Exit code N" is a footer BELOW the output, at the leading edge, with text (`OutputExitLabel`, `Sources/AgentViewKit/Content/OutputChrome.swift:74`).
- `Sources/AgentViewKit/Terminal/TerminalView.swift:247` and `:252` (`footer`): the exit label, and the "Running" progress with the text "Running", BELOW the output, at the leading edge.
- `Sources/AgentViewKit/Items/ToolCallView.swift:476`: the MCP server status of a tool call is a `StatusCaption` (symbol and text) after the header control.
- Already in place: tool call (`ToolCallView.swift:616`), user message (`UserMessageView.swift`, `SendStateSymbol`). No status: agent message, thought. Out of scope (cards and buttons keep their text, user 2026-12-05): side card, elicitation cards, permission card, composer.

## What

- [ ] `CommandOutputView` and `TerminalView`: the exit status and the running status move from the footer to the header line (`header`, `.editorBlockHeader()`), after the `Spacer` and before the Copy button, as the tool call status stands before its chevron. Success: the symbol only. Failure or signal: the symbol and the exit code number only ("✕ 1"). Running: the live progress mark only, with no "Running" text. The full text ("Exit code 1", "Running") is the help tag and the accessibility label. Keep the identifiers `footerIdentifier` and `progressIdentifier` on the new views. Remove the footer.
- [ ] `OutputExitLabel` (`OutputChrome.swift`) becomes the header form (symbol + number on failure). `StatusCaption` keeps its other users (`ConnectionRow`).
- [ ] `ToolCallView.swift:476`: the MCP server status is the status symbol only (as `SendStateSymbol`: `EditorSymbolImage` with the tone, the label as help and accessibility label, the same identifier).
- [ ] The flat form of a row draws the same layout: `Sources/AgentViewKit/Thread/TranscriptRowChrome.swift`, `TranscriptRowMetrics.swift` (`exitLabel` atom), `TranscriptRowNode.swift` and `TranscriptFlatRow.swift`, for the command output and terminal blocks of a tool call.
- [ ] Gallery: add the command output (exit 0, exit 1, running) and a terminal block to `thread-status-symbols` (`ScreenshotTests/Tests/ScreenshotTests/SnapshotFixtures.swift` `statusRowsSession`), so all message statuses show in one image.

## Acceptance Criteria

- [ ] In a laid-out `CommandOutputView` with exit 1, the element `CommandOutputView.footerIdentifier` has the midY of the header line (within 1 pt) and its maxX is left of the Copy button; it shows the text "1" and not "Exit code"; its accessibility label and help are "Exit code 1".
- [ ] With exit 0 it shows no text. While running (no exit code), the progress mark is on the header line and no "Running" text shows.
- [ ] The same for `TerminalView`.
- [ ] The MCP server status of a tool call shows no text and keeps its accessibility label.
- [ ] `TranscriptFlatRowTests` and `TranscriptRowHeightsTests` pass for the tool call rows with output.

## Tests

- [ ] Add `Tests/AgentViewKitTests/Content/OutputStatusPlacementTests.swift` (with `ControlProbe.host`, a window that is never ordered in) for the criteria. They fail before the change.
- [ ] Root `swift test`: all pass.
- [ ] Hosted tests that read the footer (`swift test --package-path IntegrationTests --filter "CommandOutput|Terminal"`), and the gallery, through the testudoapp-c2 START/DONE queue.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.