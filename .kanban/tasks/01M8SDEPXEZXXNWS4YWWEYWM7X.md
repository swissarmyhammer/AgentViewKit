---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sdf5mceashqd0nq0p6dcq6
  text: |-
    ### change of the spec (user, via testudoapp-4f, 2026-12-01)
    "the content use should be 'on by default'": before the first `usage` update, the gauge shows EMPTY (0%), not nothing, so it is always visible. This replaces "nothing when the session has no usage" in the What and in the criteria: with no usage, the span is a gauge with the fraction 0 and the accessibility value "0% of context used".
  timestamp: 2026-12-01T18:21:59.308800+00:00
position_column: todo
position_ordinal: '8180'
title: 'A $gauge reference in the context module: a SwiftUI Gauge of the context used'
---
## What
User order (Testudo ^1c29x01, D228): "a context usage meter ... a swiftui guage showing how much context is used".

Add `gauge` to `ContextModule.references` (`Sources/AgentViewKit/StatusLine/StatusLineModules.swift:534`). The renderer (`StatusLineRenderer.swift`) gives a new span kind for it (for example `.gauge(fraction:)` in the span enum), and `StatusLineView` draws it as a SwiftUI `Gauge` with the circular capacity style (`.accessoryCircularCapacity`, or the closest style on macOS), small enough for one line:
- value = used / size of the `usage` update (`input.contextUsed`, `input.contextSize`), clamped to 0...1;
- tint = the style of the first `thresholds` entry whose `below` is above the percentage (the same rule as the text style of the module);
- accessibility value "<n>% of context used" (localized);
- nothing when the session has no usage (no size, or size 0).
The plain-text form of the span (for the text rendering and the accessibility label of the line) gives the percentage. The `statusline` presets do not change.

## Acceptance Criteria
- [ ] A format with `$gauge` renders a gauge span with the used fraction, and no span without usage.
- [ ] The gauge tint follows the thresholds.
- [ ] The view draws a SwiftUI `Gauge` for the span, with the accessibility value.

## Tests
- [ ] Unit tests in `Tests/AgentViewKitTests/StatusLine/`: the fraction (with clamping), no span without usage, the tint at each threshold, the accessibility text. RED first.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar