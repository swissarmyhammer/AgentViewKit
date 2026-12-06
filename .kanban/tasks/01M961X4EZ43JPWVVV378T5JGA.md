---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8480
title: One shared row header, one card and one section rule give each conversation row one look
---
## What
The user (2026-12-06): the green checks must be consistent, and all the way to the right. Make a base for messages with status, expansion and tools, not an independent layout in each row. All the messages must be consistent. The expanded tool calls are the worst case: the nested boxes, the status symbols, the Copy buttons and the titles stand in different columns and have different fonts.

All paths are in `Sources/AgentViewKit/`. This is one layout rule, so one card changes all the rows.

### The shared parts (`Items/RowHeader.swift`)
- `RowHeader`: one header line with the slots symbol, title, detail, action and status. The status is always the last column, at the trailing edge. The action (chevron, Copy) is the column before it. An empty slot keeps its column. The symbol columns add no height, so each header line with a title of one line has one height. The font is the UI font at the caption style of the button tokens.
- `RowTitle`, `RowDetail`: the one title and the one detail text.
- `RowChevron`: the one expansion chevron. `RowToolButton`: the one tool button. `StatusGlyph`: the one status symbol with the one animation rule (replace transition, bounce when done, EditorKit `liveSymbolEffect`, Reduce Motion respected).
- `rowCard(fill:)`: the one box of each row kind: the tile padding, the inline edge, the large radius.
- `rowCardSection(fill:)` and `rowCardSectionOutset()`: a code block or an output in a card is a section in the whole width of the card, with a rule above it, and below it when other content follows. It is not a box in a box. The same view outside a card is a card of its own.

### The rows
- [ ] Messages (`Items/MessageItemView.swift`, `Items/TranscriptMessageView.swift`, `Items/UserMessageView.swift`, `Items/MessageHeader.swift`): `MessageHeaderLine` is a `RowHeader` with the symbol of the sender. The row is a card. `RowDisclosureSlot` and `codeBlockOutset` are removed.
- [ ] Thought (`Items/ReasoningView.swift`): `RowHeader` with the think symbol and `RowChevron` in a plain button. The value of the button is "Expanded" or "Collapsed".
- [ ] Tool call (`Items/ToolCallView.swift`): `ToolCallHeaderLabel` is a `RowHeader`. The MCP server status and `BackgroundRunCaption` stand in an overlay that is also a `RowHeader`, so no row has padding math. `toolCallHidesStatus` is removed. The body stacks its parts as sections of the card.
- [ ] Terminal, command output, code block (`Terminal/TerminalView.swift`, `Content/CommandOutputView.swift`, `Content/OutputChrome.swift`, `Code/CodeBlockView.swift`, `Code/EditorBlockChrome.swift`): `RowHeader`. The number of a failed exit stands in the detail slot (`OutputExitCode`). A terminal that runs shows the live status symbol, not a spinner. In a tool call, the command output shows the title "Command output", and only the exit status of a failure with its number, because the header of the call shows the command and the status.
- [ ] Plan (`Status/TaskListView.swift`): a card. The header has the plan symbol. Each step is a `RowHeader` with the priority as its symbol and the status in the last column.
- [ ] Error, compaction, message from another session, JSON disclosure, activity timeline (`Items/ErrorView.swift`, `Items/CompactionEntryView.swift`, `Items/SessionMessageView.swift`, `Items/JSONDisclosure.swift`, `Activity/ActivityTimeline.swift`): `RowHeader`, and a card for each row.
- [ ] Height cache and flat rows (`Thread/TranscriptRowChrome.swift`, `TranscriptRowMetrics.swift`, `TranscriptRowNode.swift`, `TranscriptRowContent.swift`, `TranscriptFlatRow.swift`): the tree has the nodes `card`, `section` and `space`. The metrics hold the height of the one header line. The flat row draws the edge of the card and the rules of the sections.

## Acceptance Criteria
- [ ] In one conversation, the status of a user message, an MCP server, a terminal and a step of a plan stands in the last column of the row (tolerance 1 pt).
- [ ] The chevron of a thought and the Copy button of a code block and of an output stand one column before the status column.
- [ ] The title of each row and of each section of an expanded tool call starts at one x.
- [ ] In an expanded `execute` call with an input, a command output with a failed exit and an output, each section header has the action column and the status column of the row header. The exit code number of the failure shows.
- [ ] Each row kind has the same card: inset, edge, radius. An empty agent message shows no card.
- [ ] The chrome rule heights are equal to the heights of the real rows.

## Tests
- [ ] `Tests/AgentViewKitTests/Thread/RowStatusColumnTests.swift`, `Thread/BlockChromeConsistencyTests.swift`, `Content/OutputStatusPlacementTests.swift`, `Items/UserMessageSendStateTests.swift` and `Theme/SymbolColumnRowTests.swift` hold the new columns.
- [ ] New: `Tests/AgentViewKitTests/Thread/ToolCallSectionColumnTests.swift` holds the columns of the sections of an expanded `execute` call.
- [ ] `Tests/AgentViewKitTests/Thread/TranscriptRowChromeTests.swift` and `TranscriptRowHeightsTests.swift` pass.
- [ ] `SnapshotFixtures.statusRowsSession` in `ScreenshotTests/Tests/ScreenshotTests/SnapshotFixtures.swift` has a plan, a compaction and an error, so one image shows each row kind.
- [ ] `swift test` passes in the package root, and the IntegrationTests suites of these views pass.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.