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
- actor: claude-code
  id: 01m8vfw89qkz6ygg8xqz3jhmfm
  text: 'Implementation written (first build runs now). RED was a compile failure of the new tests (new types and cases missing). Added: `ContextUsageRamp` (pure ramp, bisection on a black/white mix in sRGB, so the HSB hue stays), `ContextUsePresenter` + `ContextGaugeAnchor`, `ContextUsagePopover` (Swift Charts donut), verb `showContextUse` in the new group `statusBar`, View menu place, symbol `chart.pie`, 5 catalog strings. Merged local main (8a756975, key screen `statusBarContext`) and added key screen `statusBarContextPopover` with its note. Decision: a legend row of a part with 0 or fewer tokens has a clear space in place of a chip, so its text stays in line.'
  timestamp: 2026-12-02T13:42:34.039494+00:00
- actor: claude-code
  id: 01m8vgntanhwye5ybh3s79m3y3
  text: |-
    Build and tests.
    - Compile trap: in StatusBarItems.swift a private `ViewModifier` with `func body(content: Content)` does not compile, because the file imports FoundationModelsACP and its `Content` type hides the associated type. The modifier uses `Self.Content`.
    - A SwiftUI static text gives its text as its accessibility VALUE, not its label. The popover tests read values.
    - `swift test` in the root: 2385 tests in 298 suites passed, and 58 tests in 12 suites passed. No new warning. A warning that was on main before this work stays: StatusLineView.swift, "immutable value 'style' was never used" (not in this diff).
  timestamp: 2026-12-02T13:56:31.701617+00:00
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