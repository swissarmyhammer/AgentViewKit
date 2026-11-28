---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8h0a14vnzb0fgd0j0q2eqwj
  text: |-
    Causes found with probes (prints and a swizzle of NSClipView, all removed):
    1. Top report: MovingThread lays the host out before it puts the host in a window. SwiftUI keeps the content offset pending until viewDidMoveToWindow (HostingScrollView.flushPendingContext). The scroll geometry then reports y=0 for one pass, and the window mounts rows 0..<9 (their editors are made). This also unpinned the manager and ended keepsBottomRows. In a host that is in a window before its first layout, this pass does not occur.
    2. Extra rows at the bottom: before the first report, the window mounted the rows of a fallback viewport of 1000 pt at estimated heights (rows 105..119 for 120 answers). After their layout, only 115..119 were in view. This occurred in every condition, also with the height cache and in a window.
    3. Anchored offset past the bottom: apply() anchored on row 115 with the old geometry, but the record offset was already at the bottom of the new geometry, so it wrote 9156 with a max of 8752.
    Fixes: ConversationView.isStarting (ends at the first scroll(to:), a live phase, or onAppear with an unpinned manager) goes to TranscriptMountPlan.startsAtBottom. In the start, the window mounts TranscriptRowGeometry.bottomRows(filling: height + topInset, isKnown:), which stops at the first row of unknown height (TranscriptElementHeights.isKnown). In the start, a geometry away from the bottom is ignored, and keepsRowsInView is false. anchoredOffset(_:anchorRowKey:from:viewportHeight:) is clamped to bottomOffset, and the stack computes the move from the report offset.
    Test fallout: the tests that move the clip view in the same main-actor job as the mount (TranscriptBarBandTests, TranscriptRowRedrawTests) now await MovingThread.finishStart().
    ^6cqgyfz is NOT covered: the first scroll still uses scrollTo(id:anchor:.bottom), and the transient bottom inset was not reproduced. In all 48 start conditions (bars of 0/150 included) the list ends at the bottom, so there was no RED for that card. I left it open.
  timestamp: 2026-11-28T11:58:03.931694+00:00
- actor: claude-code
  id: 01m8h0a5hgck0swr01w5bb8wvb
  text: |-
    ### implement — changed
    - evidence: commit 907b812e; 13 files: ConversationView.swift, TranscriptElementHeights.swift, TranscriptMountPlan.swift, TranscriptRowGeometry.swift, TranscriptRowStack.swift, ARCHITECTURE.md, MovingThread.swift, ConversationStartTests.swift (new, 2 tests x 24 conditions: 120/312 answers, no cache / heights before / after the first scroll, layout before window / in window, bars 0/150), TranscriptRowGeometryTests (+2), TranscriptViewportTests (+1), TranscriptBarAnchorTests (jump to the middle, first row in view), TranscriptBarBandTests, TranscriptRowRedrawTests.
    - RED: onlyTheRowsInViewAtTheBottomBecomeRealInTheStart failed in 12/12 of the first matrix (real 105..119 + 0..8, in view 115..119). The 3 unit tests failed on stubs.
    - GREEN: new and changed tests 10 runs alone, 10/10 passed. Root swift test: 2112 tests / 263 suites + 59 XCTest-run tests passed, 0 issues.
    - next: /review. ^6cqgyfz stays open (not covered).
  timestamp: 2026-11-28T11:58:08.432540+00:00
- actor: claude-code
  id: 01m8h0ssxzw1ty0fxt2fekn0n5
  text: |-
    ### commit — changed
    - evidence: merge f9a0cf2e (local main b0014fd7 into 907b812e). Conflicts in ConversationView, TranscriptMountPlan, TranscriptBarAnchorTests, TranscriptBarBandTests, TranscriptViewportTests: resolved so that both sides stay (isStarting + ConversationScrollSettle; bottomPositions uses position(ofIndex:); the shared bar setup thread(answers:) awaits finishStart(); the jump-to-middle bar anchor test stays). TranscriptRowGeometry.bottomRows now reads the tops, because main removed `spacing`.
    - tests: new and changed tests 5 runs alone, 5/5 passed. Root swift test: 2126 tests / 265 suites + 59 tests / 12 suites passed, 0 issues.
    - next: /review.
  timestamp: 2026-11-28T12:06:40.831960+00:00
- actor: claude-code
  id: 01m8h17qbkdse30srj359gtvxv
  text: |-
    ### review — clean
    - evidence: review sha b0014fd7..f9a0cf2e; 0 findings, 0 confirmed, 4 refuted; 12 files reviewed, ARCHITECTURE.md not reviewed (no validator matches).
    - next: none. The card is in done.
  timestamp: 2026-11-28T12:14:16.947365+00:00
position_column: done
position_ordinal: ffffffffc080
title: 'First layouts: a report at the top of the list, and anchored offsets past the bottom'
---
Found in ^dwybk4c (2026-11-28). In the first layouts of a ConversationView at the bottom (120 answers, no height cache, TranscriptRowAnchorTests), the stack applies a geometry while the scroll offset is 0 (report rows 0..<9), between two passes at the bottom. That report can unpin the list or not, with the order of the SwiftUI reports. Also the stack writes anchored offsets past the bottom offset (scrollOffset.y 9156 and 9560 with a max of 8752).

TranscriptBarAnchorTests.aRowInViewMovesOnlyByTheScrollWhenTheRowsUnderTheBarGetTheirHeights moves the clip view to the middle and measures the last row in view, the pattern that made TranscriptRowAnchorTests depend on the order of the tests.

## What
- [ ] Find why the list has offset 0 in a layout of the first scroll to the bottom, and remove that pass.
- [ ] Clamp the anchored offset to the bottom offset, or tell why not.
- [ ] Make TranscriptBarAnchorTests jump to the middle and measure the first row in view, as TranscriptRowAnchorTests does.

## Tests
- [ ] A test that fails when a layout of the first scroll to the bottom reports the rows at the top.

#perf