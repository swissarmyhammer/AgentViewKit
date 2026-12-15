---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9cvfwhfy20wezry3g3ads7w
  text: 'Also from the fix round (08ebd93d): no hosted test covers Scroll to Top AT the top edge (`isAtTopEdge`, `ConversationLayout.showsTopEdge`: offset + topInset <= tolerance; the start values reported with onChange(initial: true)). Add one hosted test: list at the top, run the command, no anchor stays and no scroll target is sent.'
  timestamp: 2026-12-09T07:32:37.039292+00:00
position_column: done
position_ordinal: ffffffffffa380
title: 'Scroll to Top / Bottom: review nits of b3aa64f1'
---
From the review of gvwfnbd (2026-12-09), not blocking:
- Symbol pair: Scroll to Top `arrow.up.circle` does not pair with Scroll to Bottom's `arrow.down`; pick a matched pair (both `.circle`, or another pair; `arrow.up` is Send, `arrow.up.to.line` is Load Earlier). Visible to the user: check with SymbolConceptTests.
- `firstLoadedItemID` is never cleared when the ConversationView goes away; a later host list that shares the same anchors gets a stale id.
- `emptyThreadReason` is a whole check in the reason chain for one verb; fold into `reason(for:)`.
- Scroll to Top uses `noteJump` (jump model) while Scroll to Bottom uses `pinToBottom`: in the gap before the first report, an append can pull the view back to the bottom (same as Previous/Next Prompt). Consider one shared jump rule. #nit