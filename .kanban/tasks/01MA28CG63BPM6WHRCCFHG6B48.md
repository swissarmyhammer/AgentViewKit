---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe780
title: 'Context gauge: a filled horseshoe arc in the colour of the level (gray track, green → amber → red fill, rounded end cap)'
---
User decision (dialog): "Filled arc, text's colour". Custom 270 degree horseshoe (Circle().trim) replacing the system gauge: gray track, the filled part in the same green → amber → red ramp as the percentage text (the ramp colour already computed for the text), a rounded end cap visible in light and dark; arc length = amount, colour = level, agreeing with the text. Default capsule and minimal round forms; states 0%, 45%, 85%, 100% and over the limit; light and dark; reduced motion (no animated sweep), increased contrast; the accessibility value stays the percentage. Picture tests + gallery rows (status-bar-context); lands on main by itself when green; send the coordinator the two pictures' paths (light, dark). Files: Sources/AgentViewKit/StatusLine/StatusBarItems.swift, StatusLineGauge, ContextUsageRamp.swift. #statusline #gauge