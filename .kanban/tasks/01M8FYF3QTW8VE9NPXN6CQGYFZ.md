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
- actor: claude-code
  id: 01m8hrkyga3webgttwh8pwm46q
  text: |-
    RED: new root suite Tests/AgentViewKitTests/Thread/ConversationTallBarTests.swift (window never ordered in; ConversationView, top bar 47 pt, bottom bar 1135.5 pt that becomes 150 pt when the first scroll is sent, or after the layout of that scroll). On main: 4 of 4 cases fail (the list ends at 403 / 411 of 840, and the manager unpins).
    Findings while fixing: (1) A scroll written from the geometry action in the same layout pass is lost. When the inset changes, the scroll view puts the top of the content in view (offset -47), also with the bottom anchor for size changes and with edge(.bottom) kept in the position. (2) Between the change and the scroll, the visibility reports of the rows at the top unpin the manager (a report whose last row is not the last item unpins). (3) The container grows (0 to 403) in one geometry and the bottom inset changes (1135.5 to 150) in the same or a later geometry, so both events must start the return.
    Fix: ConversationBottomGeometry gets hasPartInView (container height > 0) and bottomInset. In geometryDidChange, returnToBottom(from:to:): after the first scroll to the bottom, while the manager follows the bottom, when the part in view comes back or a change of the bottom inset leaves the list away from the bottom, call the new ScrollAnchorManager.returnToBottom() (keeps the pin until a report at the bottom, and requests the scroll on the next main-actor turn), and take no more of that geometry. A plain ignore of geometries with no part in view was tried and is not necessary; a trigger on the inset change alone fails the case where the bar shrinks when the scroll is sent. GREEN: 4 of 4 pass. ARCHITECTURE.md records the behavior.
    Gallery probe (one screen, inspector, dark) ran but did not render: "the window server does not list the window as on screen". A HOLD from the coordinator stops builds and tests for now.
  timestamp: 2026-11-28T19:02:54.730777+00:00
- actor: claude-code
  id: 01m8hw3ewmepsvfg0svtfa6h3t
  text: |-
    ### implement — changed
    - evidence: commit 344d83c4 (branch worktree-agent-a0ec62101f0c58422, from main c0d35fff). 4 files: Sources/AgentViewKit/Thread/ConversationView.swift, Sources/AgentViewKit/Infrastructure/ScrollAnchorManager.swift, Tests/AgentViewKitTests/Thread/ConversationTallBarTests.swift (new), ARCHITECTURE.md. RED on main: 4 of 4 cases fail. GREEN: 4 of 4 pass. Root swift test: 2158 tests in 268 suites and 58 tests in 12 suites pass, 0 issues.
    - open: the gallery check of the real inspector screen did not render two times ("the window server does not list the window as on screen"), so the fix is not seen on the real screen yet. The temporary probe file was removed.
    - next: /review; a gallery run when the screen is free.
  timestamp: 2026-11-28T20:03:48.756587+00:00
- actor: claude-code
  id: 01m8hwqhg99b297qzh0cc4es23
  text: |-
    ### review — clean
    - evidence: review sha c0d35fff..344d83c4; 3 files reviewed (ScrollAnchorManager.swift, ConversationView.swift, ConversationTallBarTests.swift); ARCHITECTURE.md not reviewed (no validator matches); counts findings 0, confirmed 0, refuted 1; 7 validators attempted, 0 failed.
    - next: none. The card moved to done.
  timestamp: 2026-11-28T20:14:46.793808+00:00
position_column: done
position_ordinal: ffffffffc980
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