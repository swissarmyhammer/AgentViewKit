---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffdf80
title: 'Token counts are written by one rule (TokenCountText): 32,768 → "32K", 64,000 → "64K", 1,048,576 → "1M"'
---
Coordinator rule, decided for app and kit: a count that is a whole multiple of 1,024 is shown divided by 1,024 (32,768 → "32K", 65,536 → "64K", 131,072 → "128K", 1,048,576 → "1M"); any other count to the nearest thousand (64,000 → "64K", 200,000 → "200K", 48,213 → "48K"); below 1,000 the plain number; millions "1M", "1.5M". One public formatter in the kit (TokenCountText, locale-aware suffix kept simple), used by every place that writes a count: Sources/AgentViewKit/StatusLine/ContextUsageChart.swift (lines ~81-86 used/size, ~125 part tokens: tooltip, accessibility), Status/UsageRingView.swift (~114-115 numerator/denominator), StatusLine/ContextUsagePopover.swift, Status/ContextUsageView.swift, Inspection/TurnUsage.swift, GenerationInspection, StatusBarItems gauge tooltip/accessibility value. Tests for each example above, plus 0, 999, 1,000, 1,024 (→ "1K"), 1,500,000 ("1.5M"), negative guard, and each site's text. Decide the exact rounding at the boundaries (999,500 → "1M"? keep "1,000K" impossible) in the doc comment. #tokens