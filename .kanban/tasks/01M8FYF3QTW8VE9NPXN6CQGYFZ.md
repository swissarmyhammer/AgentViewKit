---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8h0a7j3z8gakwcbbvscmwh5
  text: 'Checked in ^mbzdaw3 (commit 907b812e): ConversationStartTests runs 48 start conditions (120/312 answers, with and without the height cache, a layout before the window or in the window, bars of 0 and 150 pt). In each condition, the list ends at the bottom. The first scroll still goes to the last row (scrollTo(id:anchor:.bottom)). The transient bottom inset of the inspector screen was not reproduced, so this card has no RED yet and stays open.'
  timestamp: 2026-11-28T11:58:10.499009+00:00
position_column: todo
position_ordinal: '8780'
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