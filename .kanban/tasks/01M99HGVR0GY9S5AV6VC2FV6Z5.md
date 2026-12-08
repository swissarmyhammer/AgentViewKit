---
assignees:
- claude-code
position_column: todo
position_ordinal: '8480'
title: StatusLineView.gaugeRow binds the style of a gauge and does not use it (build warning)
---
Build warning seen in each lane build of 2026-12-07: "immutable value 'style' was never used" at Sources/AgentViewKit/StatusLine/StatusLineView.swift:505, `case .gauge(let fraction, let percentage, let style):` in `gaugeRow`. From commit 6ab6705c (2026-12-03). Not a lint matter only: TestudoApp D228 says the `minimal` status bar preset shows the gauge "with no threshold tint", and (g) gives the gauge a green-yellow-red gradient. Find out if the gauge must use the style (the threshold color, or none for `minimal`) and the code lost it, or if the style is no longer used since the gradient of D228 (g) — then remove the style from the segment, not only the binding. Check StatusLineGauge, StatusLineGaugeSegment and the gallery images of both presets. #bug