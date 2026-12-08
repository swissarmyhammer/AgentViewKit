---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9bd6hy5knxhnwz7240g0jfk
  text: 'The name (2026-12-08, a full unit run of the row-focus lane, a change that could not affect it): `ConversationTallBarTests.theListStaysPinnedAfterTheBarGetsItsHeight(_:)`, case `.whenTheScrollIsSent`: "recorded an issue at ConversationTallBarTests.swift:145:7: Expectation failed: anchors.isPinnedToBottom". Full log: /private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/9c5b79d5-efd5-4418-8285-2c99ce4e6d80/scratchpad/full.log. Next: read the test and the pin logic of ScrollAnchorManager; find what the case `.whenTheScrollIsSent` depends on (an order of the scroll and the bar height, a run loop turn, a clock) and make it deterministic with a seam or a gate. No repeat runs to reproduce it.'
  timestamp: 2026-12-08T18:03:36.773455+00:00
- actor: claude-code
  id: 01m9besrcq5fgvhezyvcaeajzd
  text: 'Done 2026-12-08: a PRODUCT race (fix 0c203d02). In one layout pass SwiftUI calls the scroll geometry action and the visibility action in an order that changes with load; a visibility report of the top rows first unpinned ScrollAnchorManager, and returnToBottom then sent no scroll: the list stayed at the top. Fix: ConversationGeometryRecord; both actions take the geometry first. Seam ConversationGeometryActions; forced-order test theListStaysPinnedWhenTheReportsComeBeforeTheGeometry (red before, green after). Unit 2588/320. Review: no important finding; nits: the transform now has a side effect (harmless, take() diffs); @State with a class allocates per init; held runAll after the last layout; the take() doc does not say the first record also sets `taken`; the fix assumes SwiftUI runs the transform before the visibility action of the same pass (the test supports it; no doc promises it).'
  timestamp: 2026-12-08T18:31:34.551236+00:00
position_column: done
position_ordinal: ffffffffff9080
title: An unknown unit test of AgentViewKitTests fails some of the time
---
2026-12-08, worktree AgentViewKit-revert-field (main 34b0b8c7 + a test-only change): one unit run ended "Test run with 2553 tests in 317 suites failed after 131.324 seconds with 1 issue" (exit 1); the next run with no change passed (2553 / 317). The output filter hid the name of the failing test. The changed code was not in the unit suite, so the failure is an existing test that does not always give the same result. Rule: no repeat runs to find it. Next step: each unit run keeps its full log (no filter that hides `✘ Test` lines with the name and the `recorded an issue at` line); when it fails again, read the test, find the race or the clock or the order it depends on, and make it deterministic with a seam or a gate. #bug #test