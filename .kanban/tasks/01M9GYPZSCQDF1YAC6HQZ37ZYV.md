---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vrrd8nm1wb7thvx64xzk90
  text: 'Decided: fix in the card (EditorKit''s square is not changed from here). New `CardMinimumHeightLayout` (HumanInTheLoop/CardMinimumHeightLayout.swift): a one-subview Layout; for a zero-height proposal it gives min(squeezed, ideal) height, else the card''s own size. `PermissionView.body` ends with `.cardMinimumHeight()`; `RequestDeck` uses the same `minimumHeight(of:width:)` (the helper moved out of the deck, no copy). RED: new unit PermissionViewMinimumHeightTests (no description; and a command subject with a terminal) failed with 74.0 > 72.08 and 116.92 > 116.08. GREEN: those, RequestDeckMinimumHeightTests, and hosted PermissionViewHostedTests, RequestDeckHostedTests, RequestCard*: 69 passed.'
  timestamp: 2026-12-15T02:33:27.061731+00:00
position_column: done
position_ordinal: ffffffffffc380
title: 'PermissionView alone: minimum height is more than its height at the card width'
---
Found by ^rg5d8st (integ fix, 2026-12-10). Measured with NSHostingController in a unit test: a PermissionView alone with ScriptedSession.permissionParams (Allow, Reject, no description) has a minimum height (sizeThatFits(in: .zero)) of 74.0, and a height of 72.08 at width 640.

Cause: at a zero width, each EditorButton with an icon shows its icon alone, in a square as high as the longer side of its symbol (EditorKit EditorIconSquareLabel). A wide symbol makes that square higher than the captioned button (24 pt): text.bubble (Reject with Comment…) 26, apple.terminal (terminal link) 27, switch.2 (Approve and Switch to Auto Mode) 25.

In a RequestDeck the contract holds: DeckStackLayout.minimumHeight(of:width:) takes the smaller of the squeezed height and the ideal height. A host that places PermissionView alone still gets the larger minimum. PermissionViewHostedTests.theMinimumHeightOfTheCardIsNotMoreThanItsHeightAtTheCardWidth passes only because its fixture has a description.

Decide: fix in the card (for example the same min-of-ideal rule around the card), or in EditorKit (an icon-only square no higher than the captioned button). Test: the card-alone check with no description, and with a command subject that has a terminal. #layout