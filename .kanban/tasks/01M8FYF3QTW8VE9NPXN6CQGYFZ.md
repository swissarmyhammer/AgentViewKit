---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8h0a7j3z8gakwcbbvscmwh5
  text: 'Checked in ^mbzdaw3 (commit 907b812e): ConversationStartTests runs 48 start conditions (120/312 answers, with and without the height cache, a layout before the window or in the window, bars of 0 and 150 pt). In each condition, the list ends at the bottom. The first scroll still goes to the last row (scrollTo(id:anchor:.bottom)). The transient bottom inset of the inspector screen was not reproduced, so this card has no RED yet and stays open.'
  timestamp: 2026-11-28T11:58:10.499009+00:00
- actor: claude-code
  id: 01m8hqn79xym3py7v5wr1wrkqz
  text: 'Reproduced in a root probe (window never ordered in, 480x600, top bar 47, 8 answers). Condition: the bottom bar is taller than the list (1135.5 pt) when the first scroll to the bottom is applied, and gets its real height (150 pt) after it. Raw ScrollGeometry: while the bar is that tall, containerSize.height is 0. In that state the geometry reads as near the bottom, so the list releases the row of the first scroll (positionedByUser). When the bar shrinks, the container goes from 0 to 403 pt and the offset goes to -47 (the top), although the size anchor is .bottom. The kept row is not applied again, the list unpins, and the stack then writes scrollTo(y: 8). The list ends at 411 of 840 (bounds minY -39). Same result when the bar shrinks after the scroll is sent, after its layout, or after a later run loop pass. No failure when the bar shrinks before the first scroll. The headless AgentThreadView with the inspector selection does not give the tall bar (the inspector does not open without a real window), so the probe drives the bar height directly. Cause: a scroll geometry with no part in view (container height 0). Plan: ignore such a geometry, and when the part in view comes back while the list follows the bottom, scroll to the bottom again.'
  timestamp: 2026-11-28T18:46:07.933233+00:00
position_column: doing
position_ordinal: '8980'
title: The first scroll to the bottom of a thread ends at the bottom without a later layout pass
---
Found on 2026-11-27 in the work of ^6fax5yx (worktree virtual4, probes of the inspector gallery screen).

## Problem
In the inspector gallery screen, the bottom bar first gets a transient content inset of 1135.5 pt, the list unpins, and then it pins again. The first scroll to the bottom then goes to the last row (`ConversationLayout.scrollToLastRow`, `scrollTo(id:anchor:.bottom)`). That scroll first lands away from the bottom (log: visible rect minY -11, with content 703 pt and an inner height of 497.5 pt). The list ends at the bottom only when a later layout pass comes, in which SwiftUI applies the kept row id again (for example, when a row leaves the kept margin of the virtual stack). With no such pass, the image shows the list away from the bottom with the pill. ^6fax5yx removed the two causes of a missing pass, but the dependency stays.

## What
- [ ] Find why the first application of the row id lands away from the bottom (stale frame of the row, or the bottom inset).
- [ ] The first scroll ends at the bottom with no later pass.

## Tests
- [ ] RED first: a certain root unit test that reproduces the transient bottom inset and the first scroll.

#perf