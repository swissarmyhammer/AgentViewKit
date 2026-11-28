---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8h6xw574cm6vxv9b48hmrty
  text: |-
    Work on branch worktree-agent-ab5127c837571196f (base main 47c09f3e), commits 9abf61de (RED) and 604e7feb (GREEN).

    What changed:
    - The press gesture of a still view is now on a clear press site (TranscriptStillPressSite), an overlay of the still view. The site is only in a waiting row at rest. Before, the gesture was always there, with the mask `.none` when the row moved.
    - The row hover moved from TranscriptRowElement into the form of the row (TranscriptStaticRow.onHover). The views of the real row have `.onContinuousHover` around them. A flat row gives the hover only to its press site at rest. Thus a flat row that moves has no hover responder, no gesture and no menu site. The sites are an overlay and a background, so no identity of the still view changes.
    - New probes: TranscriptRowElement.hoverCounterKey(for:) counts the hover callbacks of a row. TranscriptStillInteraction.pressCounterKey counts the press responders that are built. The moving-row tests use a scroll of the kit, so the row keeps its hit test and a responder in the row would get the mouse moves.

    Did not work: a click probe that sends mouseDown/mouseUp directly to the NSHostingView of an unordered window does not reach a SwiftUI DragGesture. It failed on the old code too, so I removed it. The press path keeps its accessibility tests.

    Open gap: a static row that keeps the views of its real row (a custom footer, a find hit, MCP status, a live tool call, no picture) still has the row hover and the EditorKit control responders (EditorToolbarButton.onHover, EditorButtonParts .help) while it moves. To remove them with no identity change, EditorKit must change. Real rows from before the flick keep all their responders.

    ### implement — changed
    - evidence: RED: `swift test --filter TranscriptHoverAtRestTests` on 9abf61de, the 3 new count tests failed as expected. GREEN: suite 13/13 passed. The 5 new tests passed 5 times alone. Root `swift test`: 2141 tests in 265 suites and 59 tests in 12 suites passed, 0 issues. Files: Sources/AgentViewKit/Content/StaticEditorSlot.swift, Sources/AgentViewKit/Thread/TranscriptFlatRow.swift, Sources/AgentViewKit/Thread/TranscriptRowElement.swift, Sources/AgentViewKit/Thread/TranscriptStaticRow.swift, ARCHITECTURE.md, Tests/AgentViewKitTests/Thread/TranscriptStillResponderTests.swift, Tests/AgentViewKitTests/Thread/StaticRowHost.swift.
    - next: a release flick trace to measure the hover update. The card stays open for the gap in EditorKit for static non-flat rows.
  timestamp: 2026-11-28T13:53:45.639037+00:00
- actor: claude-code
  id: 01m8h9rx4mka9c9b3g7pjv1kxw
  text: |-
    Second pass (worktree agent-ab1355269a2ae9a3f, base zqflat f3e47c11). Code and tests are written. They are not built yet: the machine is on hold until GO.

    Choice: the real views leave the row. They do not stay hidden. SwiftUI keeps the responders of each view in the tree. The release trace shows that the hover update walks responders under allowsHitTesting(false) too. To take the responders out of real views that stay, each responder site must change, and EditorKit must change too (EditorToolbarButton .onHover/.help, EditorLabel). The state of the editors is outside the views: the EditorModel of each part is in CodeBlockModelCache and adopts the prepared measure, and the expanded state is in ExpandedBlocksStore. The cost is one mount of the rows in view at rest after a live flick.

    What changed:
    - TranscriptRowHolds.holdsWork = focus || selection || stream. TranscriptRowForm.flattensInLiveMotion(rowsMoveLive:holds:) = rowsMoveLive && !holdsWork. The rest and the mouse do not keep a row real in a live motion.
    - TranscriptStaticRow.flattensInLiveMotion: the row shows its flat form in a live motion, also with real slots or with built real views. A row with built real views shows the flat form only when the plan height equals the measured real height (TranscriptMeasuredRowHeights), within TranscriptFlatRowPlan.heightTolerance. Thus a command output with Show All (view @State) keeps its views. The frame takes the provider height while flat. No size record while flat. The flat row gets the form .still.
    - TranscriptFlatRow: contentShape(TranscriptFlatRowHitShape(coversRow: form == .waiting)). The shape is empty while the rows move. One shape type keeps the identity of the parts.
    - Tests: Tests/AgentViewKitTests/Thread/TranscriptLiveFlatRowTests.swift (17 tests). StaticRowHost gets keepsHitTestInLiveMotion, hoverProbe, menuAtTheText().
    - RED patch and full patch are in the scratchpad (zq-red.patch, zq-green.patch).

    Open gap: a row that the flat form cannot draw (custom footer, find hit, MCP status, a part with no picture) and a row with focus, selection or stream keep their responders while they move.
  timestamp: 2026-11-28T14:43:28.532286+00:00
- actor: claude-code
  id: 01m8hancrfezsbvbnyjcr4a0cv
  text: |-
    ### implement — changed
    - evidence: RED 3f96a320: `swift test --filter TranscriptLiveFlatRowTests` had 6 failures as expected (hover callbacks, message Copy button, code Copy button, the hit-shape probe, 2 pure holds tests). Each precondition passed. GREEN b213681f: 18/18 passed, then 18/18 passed 5 times alone. Root `swift test`: 2163 tests in 266 suites and 59 tests in 12 suites passed, 0 issues. Files: Sources/AgentViewKit/Thread/TranscriptStaticRow.swift, TranscriptRowElement.swift, TranscriptFlatRow.swift, ARCHITECTURE.md, Tests/AgentViewKitTests/Thread/TranscriptLiveFlatRowTests.swift, StaticRowHost.swift.
    - did not work: a hover probe around the row, and NSHostingView.hitTest (also in a scroll view), do not see a SwiftUI content shape. Both gave the same result with the old shape, the new empty shape and allowsHitTesting(false). So the content-shape change has only unit tests of TranscriptFlatRowHitShape, which were written after the code. No behavior test shows that the change is wired.
    - next: a release flick trace with the cursor over the list. A row that the flat form cannot draw (custom footer, find hit, MCP status, a part with no picture) and a row with focus, selection or stream still have responders while they move.
  timestamp: 2026-11-28T14:59:02.031534+00:00
- actor: claude-code
  id: 01m8hbxstbgg3fbc9ys7fdx3fs
  text: |-
    Third pass (worktree agent-a5ffa65c3e383b3cf, base zqflat f3e47c11): the hover shield experiment. The parent's release traces show ~2740 ms main thread per 15 s flick with the cursor over the list, ~650 ms with no cursor, and no gain from flat real rows. Thus most of the cost is the hover update of SwiftUI that walks the view tree under the mouse on each frame of the motion, independent of the row responders.

    Design: TranscriptHoverShield (TranscriptRowMotion.swift), one clear view with a content shape and an empty onContinuousHover in an overlay of the scroll content of ConversationView (the padded VStack in the EditorScrollView), only while rowsMoveLive. The shield is in the content, not over the scroll view, so the scroll-wheel and momentum events still go to the scroll view, as over a row at rest. At rest the overlay has no view. The per-element TranscriptRowsHitTest stays.

    Unit proxy for the walk: the CountingShape of a responder under the shield counts the hit tests that SwiftUI makes of it (path requests). A unit test cannot see the responder walk of the trace (responderNode, MultiViewResponder); only the release trace can measure it.
  timestamp: 2026-11-28T15:21:06.123411+00:00
- actor: claude-code
  id: 01m8hcdte0mvma7w146z44rgnw
  text: |-
    Shield probe result (unit host, 5 mouse moves over one clear responder with a CountingShape and onContinuousHover; hits = path requests of the shape, hovers = hover callbacks):
    - plain: hits 6, hovers 7
    - shield overlay (contentShape + onContinuousHover): hits 6, hovers 0
    - overlay with contentShape only, or with onTapGesture, or a ZStack top layer: hits 6, hovers 0
    - allowsHitTesting(false) on the content (with or without the shield): hits 0, hovers 0
    - drawingGroup, compositingGroup, geometryGroup: hits 6, hovers 7 (no change)
    Thus a view on top takes the hover callback, but SwiftUI still hit-tests each hover responder under it on each move. The shield does not cut the hit tests. No SwiftUI group makes the content one responder leaf. Only allowsHitTesting(false) stops the hit tests, and TranscriptRowsHitTest already gives it to each element in a live motion. RED commit b8abcf28. The GREEN code is in the working tree, not committed: test aShieldKeepsTheHitTestFromTheResponderUnderIt fails (6 hit tests under the shield). Machine on HOLD by the parent.
  timestamp: 2026-11-28T15:29:51.040900+00:00
- actor: claude-code
  id: 01m8hceyarzhrt7xrqecj1gqsm
  text: |-
    ### implement — no-change
    - evidence: hover shield experiment dropped (parent choice b). RED b8abcf28 reverted by 5e693ee1. Shield code and scratch probe removed. The tree is the same as zqflat f3e47c11. The probe numbers are in the comment above: a shield on top takes the hover callbacks (hovers 7 to 0), but SwiftUI still hit-tests each responder under it (6 of 6). drawingGroup, compositingGroup and geometryGroup change nothing. Only allowsHitTesting(false) gives 0, and TranscriptRowsHitTest already gives that to each row element in a live motion. No build or test ran after the revert (HOLD).
    - next: the hover update cost needs a different approach. The shield and the responder-leaf container do not work.
  timestamp: 2026-11-28T15:30:27.800602+00:00
- actor: claude-code
  id: 01m8hpzsrce5zdfkgpc4yayz11
  text: |-
    ### closed — will not do (user approved, 2026-11-28)
    - evidence: the large hover cost came from the trace driver that moved the clip view: SwiftUI saw no scroll phase, so `rowsMoveLive` stayed false and the rows kept their hit tests. With a real scroll (gesture events, 21 scroll phases), main 95627ced is 1847 ms and the branch with no hover responders on moving rows (604e7feb, a8642021) gives no gain (1890 ms). The hover shield experiment did not cut the hit tests (only allowsHitTesting(false) does, and the rows already get it in a live motion).
    - the work stays on branches worktree-agent-ab5127c837571196f (604e7feb), worktree-agent-ab1355269a2ae9a3f (b213681f); not merged.
  timestamp: 2026-11-28T18:34:25.932986+00:00
position_column: done
position_ordinal: ffffffffc480
title: 'Scroll: no EditorKit hover responders in the rows of a live flick, if the trace still shows the hover update'
---
From ^9ync5h3 (2026-11-28). The rows of a thread now have no hover responder of AVK: one `.onContinuousHover` on the stack (`TranscriptRowsHover`) gives the row under the mouse to `TranscriptRowHoverTarget`, and the stack takes no hit test in a live motion. The rows still hold the hover responders of EditorKit controls: `EditorToolbarButton` has `.onHover`, and each `EditorButtonParts` button has `.help` (also with an empty tooltip). The still view of each `StaticEditorSlot` has a press gesture. No unit test can count the responders that SwiftUI walks in its hover update (`EventBindingManager.enqueueHoverUpdateIfNeeded`).

## What
- [ ] Take a flick trace of the release harness after ^9ync5h3 (572f0fab, fcc9de30). If the hover update (`enqueueHoverUpdateIfNeeded`, `ViewGraph.responderNode`, `MultiViewResponder.features`) still costs more than 100 ms in a 15 s flick, continue with the items below. Else close this card.
- [ ] In a live motion, the rows have no hover or gesture responder of EditorKit controls and no press gesture of a static slot, with no change to the identity of a row (for example a background or an environment value that EditorKit reads, in an EditorKit change).
- [ ] At rest, the hover look of each control and each row action work as before.

## Tests
- [ ] A counting unit test (RED first) and the hosted hover and menu suites.

#perf