---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0ja54q9zaw4s8m0wpn9m8r
  text: 'Done on main in a94ec889 (commit 261dd03d): the cache was off while times were on; it stays on and its key counts the time line; unit tests of the count and of the heights. Release measure (2,000 rows, dropped frames per 1,000 steps after rest): times on 332 → 60, times off 14. The rest is the follow-up card s1v4y7m.'
  timestamp: 2026-12-16T23:17:00.695119+00:00
position_column: done
position_ordinal: ffffffffffdc80
title: Transcript timing keeps the row-height cache on; measure 2,000-row scroll
---
Next push, before the user's own test of TestudoApp (View > Show Times uses `.transcriptTiming(_:)`).

Check: the kit appears to turn OFF its row-height cache while timing is on (read in code by TestudoApp, not measured). If so, the cache stays on and its key includes whether the row shows a time line (that line's height is constant per text size), so a switch re-measures each row once.

Also move to EditorKit's next green main (accc098c or later; `layoutChanged(in:)` now throws).

## Acceptance
- [ ] Release measurement, 2,000-row thread, scroll end to end, times on and off: dropped frames and longest freeze
- [ ] Test: rows measured again per scroll with times on equals times off