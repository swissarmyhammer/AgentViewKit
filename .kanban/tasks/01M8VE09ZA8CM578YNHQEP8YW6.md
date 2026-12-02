---
assignees:
- claude-code
depends_on:
- 01M8VDTXHBESG7BMESJC08ZSC3
position_column: todo
position_ordinal: '8180'
title: Show Context Use command and the gauge popover with the donut chart
---
## What
Final design from the user (Testudo D228). Part 2 of 3.

- New EditorKit command "Show Context Use" (D108) in the agent command set (`Sources/AgentViewKit/Commands/`), so it is in the palette and can have a key.
- A click on the context item of the status bar (`Sources/AgentViewKit/StatusLine/StatusBarItems.swift`) runs the command. The command opens a `.popover` anchored to the gauge item.
- New `Sources/AgentViewKit/StatusLine/ContextUsagePopover.swift`. It shows:
  - the title of `ContextUsageChart`;
  - a Swift Charts donut (`SectorMark`), one sector per `ContextUsageChart` sector, with colors from the terminal palette of the theme;
  - the compact legend under it, largest first.
- The popover closes on a click outside it or on Esc.

## Acceptance Criteria
- [ ] The command is in the palette when a session with a status bar is focused.
- [ ] The command opens the popover. A second run or Esc closes it.
- [ ] With no breakdown, the popover shows the title and a two-sector donut (used, free).

## Tests
- [ ] Unit test of the command: its availability, and that its run sets the presented state.
- [ ] Unit test of the popover content (ControlProbe accessibility read of the title and legend).
- [ ] `swift test` green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar #testudo-request #feature #commands