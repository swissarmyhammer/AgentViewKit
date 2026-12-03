---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffff380
title: The context gauge shows no percentage before the first usage update
---
## What
D228 bug from the user via Testudo: before the first `usage_update`, the context gauge shows "0%". On a forked session the real use was 8%, so "0%" is "clearly wrong". The gauge must show the empty open gauge with no percentage until the first update, the same rule as the inspector of Testudo.

- `Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift`: `StatusLineSpan.Content.gauge(fraction:percentage:)` takes `percentage: Int?`; `nil` means no use yet. With no usage (or a size of 0), the gauge has `percentage: nil`, and `$percentage` has no text. The accessibility value is "No context use yet".
- `Sources/AgentViewKit/StatusLine/StatusLineView.swift`: `StatusLineGauge.centerText(percentage:locale:)` gives `nil` for `nil`, and the gauge shows no center text.

## Acceptance Criteria
- [ ] With no usage, the gauge has no percentage, no center text, and the VoiceOver value "No context use yet".
- [ ] With usage, the gauge is the same as before.

## Tests
- [ ] `Tests/AgentViewKitTests/StatusLine/StatusLineGaugeTests.swift`, `StatusBarItemsTests.swift`, `StatusLineGaugeViewTests.swift`: the no-usage cases expect `percentage: nil`, no center text, and the new value.
- [ ] `swift test` in the repo root: all pass.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug