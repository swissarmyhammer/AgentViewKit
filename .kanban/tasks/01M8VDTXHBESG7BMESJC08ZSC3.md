---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vemnvnbyf96yw5k64894tg
  text: |-
    ### implement — changed
    - evidence: RED first (ContextUsageChart and the 0% item did not compile or failed). Added ContextBreakdown, ContextUsageChart (title, sectors, fills, legend), the `.help` text of the context item, and "0%" beside the empty gauge (renderer: `$percentage` is 0 with no usage when the format has `$gauge`). swift test: 2364 tests passed.
    - note: the user then changed the gauge look to a `Gauge` with `CircularGaugeStyle(tint: gradient)`. That is new work and goes on card 01M8VE0DAA742HDE5N2SH9ZJTN's precursor (a new gauge-look card).
    - next: commit and push.
  timestamp: 2026-12-02T13:20:57.205127+00:00
position_column: done
position_ordinal: ffffffffeb80
title: Context breakdown data, gauge hover text and the 0% meter look
---
## What
Final design from the user (Testudo D228, bingo row "Context usage meter and breakdown"). Part 1 of 3. This card replaces the old menu and tooltip-text designs.

- `Sources/AgentViewKit/StatusLine/ContextBreakdown.swift`: public `ContextBreakdown`. It reads the nested key `_meta.sah.contextBreakdown` of `UsageUpdate` (`init?(usage:)`). Public API: `parts`, `Part.label`, `knownPartNames`, `label(forPart:)`, `tokens(ofPart:)`, `unknownParts`.
- New `Sources/AgentViewKit/StatusLine/ContextUsageChart.swift`: the chart data of the popover.
  - The title "<used> of <size> tokens (<percent>%)".
  - The donut sectors: one per part with more than 0 tokens, largest first, plus a free sector. With no breakdown: used and free. Each sector has a fixed terminal-palette entry for its part.
  - The legend lines "<label>  <tokens>", largest first.
- `Sources/AgentViewKit/StatusLine/StatusBarItems.swift`: on hover, the context item shows a plain `.help` tooltip with the title.
- `Sources/AgentViewKit/StatusLine/StatusBars.swift`: the default bar shows "0%" beside the empty ring, so the empty gauge reads as a meter and not as a switch.

## Acceptance Criteria
- [ ] The breakdown decode reads the nested key. It is `nil` with no key.
- [ ] The sectors, their order, their colors and the legend text are as above.
- [ ] The context item has the help text "<used> of <size> tokens (<percent>%)".
- [ ] The default bar with no usage shows the empty gauge and "0%".

## Tests
- [ ] `Tests/AgentViewKitTests/StatusLine/ContextBreakdownTests.swift`
- [ ] New `Tests/AgentViewKitTests/StatusLine/ContextUsageChartTests.swift`
- [ ] `Tests/AgentViewKitTests/StatusLine/StatusBarItemsTests.swift`: the 0% item.
- [ ] `swift test` green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.