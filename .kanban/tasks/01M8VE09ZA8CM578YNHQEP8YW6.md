---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vfgask7bv80v13331j39sf
  text: |-
    Research done.
    - Closest pattern: `exportMarkdown` (the target owns an observable presenter, `MarkdownExportPresenter`, and the view shows it) and `toggleExpandAll` (a view-state verb). The new verb `showContextUse` goes in `AgentCommandVerb`, with its own group, a View menu place, an icon and no default key (a key can be bound in the keybindings editor).
    - The target gets a `ContextUsePresenter` (observable): `isPresented`, plus the anchors of the gauge items. The verb is not available with no gauge item ("The context gauge is not shown.") and with no `usage` update. Each run toggles the state. A SwiftUI popover clears the state on Esc or a click outside.
    - `StatusBarItems` reads `\.agentCommandTarget`. The context item registers as an anchor, runs the verb on a click (and on the accessibility press action), and shows `.popover` with `ContextUsagePopover`.
    - Design change from the coordinator: the donut uses a monochromatic ramp of `\.themeAccent` (darkest step for the largest part), not the terminal palette. `ContextUsageChart.Fill` becomes `.step(index, count)` / `.free`; `fill(forPart:)`, `unknownPartFill` and `usedFill` go. New pure `ContextUsageRamp` with WCAG contrast bounds per color scheme.
  timestamp: 2026-12-02T13:36:03.379878+00:00
depends_on:
- 01M8VDTXHBESG7BMESJC08ZSC3
position_column: doing
position_ordinal: '80'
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