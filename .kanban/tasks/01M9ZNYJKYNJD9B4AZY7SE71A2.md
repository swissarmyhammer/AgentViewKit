---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd780
title: 'Paths: the terminal header shows the working directory as cut caption text, not a path chip'
---
## Where

`Sources/AgentViewKit/Terminal/TerminalView.swift:238-243`, the `detail` slot of the `RowHeader` of a terminal. Gallery images: `terminal`, `thread`, `permission-card` (the terminal that the card opens).

## What shows today

`RowDetail(Text(verbatim: cwd))`: the raw absolute path (`/Users/dev/project`, no `~`), in the caption font and the secondary colour, on one line, cut at its head with an ellipsis (`RowDetail`, `Sources/AgentViewKit/Items/RowHeader.swift:215-221`, `.truncationMode(.head)`). It has `.help(cwd)` and the label "Working directory <path>". It has no folder icon, no press, no context menu, and no way to open or reveal the folder. The inspector of the same terminal shows the same folder as a path chip that opens it, so one terminal shows its folder two ways.

## What it should be

The folder path chip of the kit in the detail slot: folder icon, folder name, parent folder with `~`. With less room it drops the parent, then the name, and keeps the icon; the command title keeps its room first. The whole path is the tooltip and the accessibility value; the label stays "Working directory <name>". A press opens the folder, as the Working Directory row of the terminal inspector does (`InspectedClientModel.openPath`, `Inspection/InspectedClientModel.swift:107-110`).

## Things to keep in step

- The static height data of a terminal row carries the folder text: `Thread/TranscriptRowContent.swift:119-120,345-347`. The header must have one height with the chip and without it (`\.chipHeightLimit` of the row), so that the static row heights stay right.
- `TerminalView.cwdIdentifier` (`terminal-cwd`) stays the identifier of the chip.

## Test that proves it

`IntegrationTests/Tests/IntegrationTests/Terminal/TerminalViewHostedTests.swift` (the check at lines 85-86 today reads the label "Working directory /Users/dev/project"): the `terminal-cwd` element is a button with the accessibility value of the whole path; at a width that holds only the command, the element is still there, its frame is a square, and no text of the path shows; the height of the header is the same with and without a cwd. A press runs the open of the recording file service. Record the `terminal` gallery image again at the narrow and the wide width.

#paths