---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8rrdbqe5tyfbtqya3vs86kn
  text: |-
    Implement notes:
    - Counter keys: the five per-kind key functions (`ConversationLayout.listCounterKey/offsetCounterKey/positionCounterKey(for:)`, `ConversationPill.counterKey/buttonCounterKey(for:)`) are removed. One helper `ConversationLayout.counterKey(prefix:for:)` replaces them. The meaning of each counter now sits on its prefix constant. Callers changed: ConversationView.swift, Tests/AgentViewKitTests/Thread/TranscriptFlickWorkTests.swift, Tests/AgentViewKitTests/Thread/ConversationPillMountTests.swift, IntegrationTests/Tests/IntegrationTests/Thread/ConversationPillMountHostedTests.swift.
    - Follow rule: new internal `ScrollAnchorManager.followsBottom` (`isPinnedToBottom && anchorID == nil`). `returnToBottom(from:to:)` and `ConversationFollowAnchor.body` read it. In `returnToBottom` the read is now the last condition of the guard; the read has no side effect, so the result is the same.
    - `contentHeight`: NOT removed. The synthesized `Equatable` of `ConversationBottomGeometry` reads it, so a change of the height alone runs the geometry action (`releaseBottomEdge`). A removal changes behavior. The `dead-code-swift` rule names this shape (assignOnlyProperty of a synthesized Equatable) and says: do not delete, write `// periphery:ignore` with the reason above it. Done so. The struct doc also had a stale "all three properties" and a stale `releaseBottomEdge` link; both corrected.
    - No build and no test run in this step (hard limit: another session measures performance). RED is the compile failure of the three new `followsBottom` tests in ScrollAnchorManagerTests.swift before the property existed; the test step must confirm GREEN.
  timestamp: 2026-12-01T12:13:59.918434+00:00
- actor: claude-code
  id: 01m8rrdejg06pwvhs0m0pn4ax3
  text: |-
    ### implement — changed
    - evidence: 6 files — Sources/AgentViewKit/Thread/ConversationView.swift, Sources/AgentViewKit/Infrastructure/ScrollAnchorManager.swift, Tests/AgentViewKitTests/Infrastructure/ScrollAnchorManagerTests.swift, Tests/AgentViewKitTests/Thread/TranscriptFlickWorkTests.swift, Tests/AgentViewKitTests/Thread/ConversationPillMountTests.swift, IntegrationTests/Tests/IntegrationTests/Thread/ConversationPillMountHostedTests.swift
    - next: test step (swift test, and the IntegrationTests package for the changed hosted test), then review
  timestamp: 2026-12-01T12:14:02.832466+00:00
- actor: claude-code
  id: 01m8rsh7pfne585qw3vy7j1ex0
  text: "### test — red\n- evidence: `swift test` at root: 2288 tests in 284 suites, 5 issues, 0 warnings from our sources. The 5 failing tests are all hover tests that send a real mouse move: TranscriptHoverAtRestTests aMouseMoveIntoAWaitingRowAtRestMakesTheRowReal, aRowKeepsItsHeightWhenAMouseMoveMountsIt, theMountThatAMouseMoveStartsParsesNoText; TranscriptRestMountTests aMouseMoveIntoARowAtRestMountsTheEditorOfThatRowOnly; TranscriptRowHitTestTests aLiveMotionHitTestsNoHoverResponderOfARow. \n- The cause is not this change. The same 5 tests fail on HEAD with the diff of Sources, Tests and IntegrationTests stashed. Each of the 4 suites passes alone, and each failing test passes alone. A filter on the 4 suites failed 3 of 4 times (one run of the pair TranscriptHoverAtRestTests + TranscriptRowHitTestTests passed). The failing tests get no mouse move: no hit test, no editor. This is the order-dependent hover state of SwiftUI in one process that card ^y4ym5m4 and commit 1199fa57 describe. I did not find one test that causes it (7 single-test pairs passed). A monotonic event timestamp in MouseMoves did not fix it; I reverted that try.\n- IntegrationTests: `swift package update` first (stale pin: ProfileLayers had no folderName), then `swift test --package-path IntegrationTests --filter ConversationPillMountHostedTests`: 7 tests in 1 suite passed. Green.\n- The new followsBottom tests, the changed counter-key tests and the pill mount tests passed in the full run.\n- next: a person decides how to make the mouse-move hover tests order-independent (new card). Then run the review step."
  timestamp: 2026-12-01T12:33:35.439617+00:00
position_column: doing
position_ordinal: '8280'
title: 'ConversationView.swift: remove the duplicate counter keys and the copied follow rule'
---
## What
A whole-file code-hygiene review of `Sources/AgentViewKit/Thread/ConversationView.swift` (2026-12-01 01:35, after the merge of ^d0c0552) found these problems in code that was there before. Fix them in that file and in `Sources/AgentViewKit/Infrastructure/ScrollAnchorManager.swift`:

- [x] `listCounterKey(for:)` (line 46), `offsetCounterKey(for:)` (line 60) and `positionCounterKey(for:)` (line 74) have the same body, with a different prefix only. Make one helper, for example `static func counterKey(prefix: String, for anchors: ScrollAnchorManager) -> String`, and use it.
- [x] `ConversationPill.buttonCounterKey(for:)` (line 1460) repeats `ConversationPill.counterKey(for:)` (line 1451). Use the same prefix helper.
- [x] The follow rule `anchors.isPinnedToBottom && anchors.anchorID == nil` is in `returnToBottom(from:to:)` (line 1035) and in `ConversationFollowAnchor.body` (line 1790). Move it into one `ScrollAnchorManager` property, for example `followsBottom`, and read it in the two places.
- [x] `contentHeight` (line 1530) is assigned and never read. Remove it, or use it.

## Acceptance Criteria
- [ ] `review file Sources/AgentViewKit/Thread/ConversationView.swift` with the code-hygiene validators gives 0 findings.
- [ ] The behavior does not change: all existing tests pass.

## Tests
- [x] A test of `ScrollAnchorManager.followsBottom`: true only while pinned with no anchor id, in `Tests/AgentViewKitTests/`.
- [ ] `swift test`: green, no warnings.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.
#cleanup