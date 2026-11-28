---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8gy00jxkn9py549h2zv9byr
  text: |-
    Research (implement step):
    - Hover: TranscriptRowElement uses `.onHover`. A "real mouse move" is told from a still cursor by the place of the mouse: the queue (TranscriptRowMountQueue) keeps the last global place that a hover callback of a row gave. A callback at a new place is a move; a callback at the same place (the list came to rest under a still mouse) is no move. The first callback has no place to compare, so it is no move. Use `.onContinuousHover(coordinateSpace: .global)`.
    - Existing tests TranscriptHoverAtRestTests move the mouse 1 pt (StaticRowHost.moveMouse). That is a real move now, so these tests change to a still mouse (all events at one place).
    - Prepared input: EK main (ea0ff6f7) has `EditorModel.adopt(_ prepared: EditorLayoutMeasure.Prepared)` (public, Sendable value). AVK never calls it yet. The worker keeps `EditorLayoutPreparedTextPart.prepared` per row; it must publish them to the main actor with the heights. StaticEditorSlot knows its text part (`picturePart`), so the slot gives the model the prepared value when it changes from still to editor.
    - EK counters of the row grid (`RowGrid.wrapMapBuildCount`) are not reachable from AVK (Coordinator.mount is internal). A public proof of the prepared mount: `SyntaxCoordinator.parseCountForTesting` stays 0 after `ensureParsed` (the model adopted the parse of the worker).
    - Right click: the flat row has no scope and no menu. EK `.commandContextMenu(_:segment:mode:unavailable:willOpen:)` puts a site view under the content; EK's app monitor runs `willOpen` of the innermost site at a right-click before AppKit hit-tests, then lays the window out. A site with `willOpen = release` on a waiting row makes the row real before the menu is built, so the real item menu shows. HostedViewHarness.contextMenu(at:) calls the same `prepareMenu(atWindowPoint:in:)`.
  timestamp: 2026-11-28T11:17:38.525623+00:00
- actor: claude-code
  id: 01m8h02nabw2xfgwyft09v15vk
  text: |-
    ### implement — changed
    - evidence: commit 97c02793 (19 files + MouseMoves.swift). Root `swift test`: 2117 tests in 262 suites + 59 tests in 12 suites passed, 0 issues. The 13 new and changed unit tests ran 5 times alone, all green. RED first: the move, right-click, height and parse tests failed before the code; the parse test also failed again on the flat path with adopt off. IntegrationTests `swift build --build-tests` is clean. The hosted tests are NOT run (shared screen).
    - hosted filter: `swift test --package-path IntegrationTests --filter TranscriptWaitingRowClickPointerHostedTests`
    - discoveries: SwiftUI gives continuous hover places only to the innermost hover responder, so the StaticRowHost tests move the mouse over the row text and not over the footer probe. The first hover callback has no last place, so a move needs 2 callbacks in the row. EK row-grid counters are internal, so the prepared-mount proof is `SyntaxCoordinator.parseCountForTesting == 0`. ⌘C writes NSPasteboard.general, so the hosted test writes the same selection (`writeSelection`) to an isolated pasteboard. Kanban write ops return the full board plan (~190k chars), which is tool friction.
    - behavior changes: each first editor mount of a slot (also of rows that are real from the start) adopts the prepared input when the cache has one. A waiting row has a context-menu site at rest.
    - next: the parent runs the hosted filter and the release flick trace (8 runs) against main; then /review.
  timestamp: 2026-11-28T11:54:02.443551+00:00
- actor: claude-code
  id: 01m8h0gws0necddrby3gf72591
  text: |-
    ### implement — changed
    - evidence: commit ea0f3900 (test only). Cause: EditorInputTextView gives only `NSStringPboardType` in `writablePasteboardTypes`, so `writeSelection(to:type: .string)` and `(types: [.string])` wrote nothing. The test now writes with `writablePasteboardTypes`, as `copy(_:)` does, and requires the write. `TranscriptWaitingRowClickPointerHostedTests`: 3 of 3 pass, 3 runs. Root `swift test`: 2117 + 59 tests pass, 0 issues.
    - next: release flick trace by the parent; /review.
  timestamp: 2026-11-28T12:01:48.832707+00:00
- actor: claude-code
  id: 01m8h17rzacwnk5qbpd79xmvkh
  text: |-
    ### review — findings
    - evidence: review sha 15519a17..ea0f3900; 2 findings, 2 confirmed, 4 refuted — Tests/AgentViewKitTests/Helpers/MovingThread.swift:279, Tests/AgentViewKitTests/Thread/StaticRowHost.swift:388 (reuse/reuse).
    - next: correct the 2 findings in the "Review Findings (2026-11-28 06:10)" section, then review again.
  timestamp: 2026-11-28T12:14:18.602588+00:00
- actor: claude-code
  id: 01m8h347v605cvgyb6wfadc5dh
  text: |-
    ### implement — changed
    - evidence: merged main 91af20c0 into the branch. f8cf166f fixes the 2 review findings (MovingThread.visibleRectInWindow, StaticRowHost.sendMouse(from:moves:step:)); both items are checked. 1199fa57: MouseMoves.send ends with mouseExited(with:).
    - cause of the 5 failures: not the start phase of ^mbzdaw3. In about 1 run in 15 of the 5 hover tests, SwiftUI took no sent mouse move in the whole process: no hover callback, and no hit test of the probe. SwiftUI keeps the hover state for the process; a test window that the mouse entered and never left, and that the test then closed, blocks the moves of later windows. On the base 15519a17, which has fewer hover tests, the old 3 suites passed 40 of 40 runs. Fixed in the test helper only, so the product does not change. Hypothesis "the real mouse is over the window at the screen origin" was ruled out with measured cursor places.
    - runs after the fix: the 3 hover suites passed 30 of 30 runs; the 5 tests passed 20 of 20 runs; root `swift test`: 2136 + 59 tests, 0 issues. IntegrationTests were not run.
    - next: release flick trace by the parent.
  timestamp: 2026-11-28T12:47:19.910425+00:00
- actor: claude-code
  id: 01m8h3bggczw7p6ystvv818433
  text: |-
    ### review — clean
    - evidence: review sha 91af20c0..1199fa57 — 3 files reviewed, 0 findings, 0 confirmed, 2 refuted, 0 failed. The 2 earlier findings (2026-11-28 06:10) are checked.
    - next: none. The card moved to done.
  timestamp: 2026-11-28T12:51:18.156406+00:00
position_column: done
position_ordinal: ffffffffc180
title: A mouse move into a static row at rest makes it real, so select, copy and the item menu work on the first try
---
## What

Since `b4facea2` (^7625j1b), a transcript row stays a static picture at rest until an interaction. Only a left mouse press (`TranscriptStillInteraction`, `Sources/AgentViewKit/Content/StaticEditorSlot.swift:117`, a `DragGesture(minimumDistance: 0)` that calls `TranscriptRowMountQueue.release(_:)`) makes the row real. The results for the user:

- A drag that starts on the picture does not select text in that drag. The picture gesture gets the mouse-down, not the editor that mounts after it (card ^hrpzmvp).
- A right-click on a picture row shows no item menu and no "Copy Code Block". A flat row (`Sources/AgentViewKit/Thread/TranscriptFlatRow.swift`) has no context menu.
- The copy button of a code block header is part of the picture.

Change:

1. A mouse move that enters a waiting row at rest makes that row real (`TranscriptRowMountQueue.release(_:)`). Use the row hover in `Sources/AgentViewKit/Thread/TranscriptRowElement.swift:182` (`.onHover`). Only a real mouse move counts. A list that comes to rest under a still cursor mounts no editor; this keeps the fix of `de7bcece`, where a hover hold at the stop mounted all editors and gave 58–75 ms hitches. While rows move live, a hover does nothing (as now).
2. A row that becomes real from a hover mounts with the prepared EditorKit layout (EK `0bc02f8c` ^hdr0fp3: prepared first mount 7–12 ms), from the prepared parts that `TranscriptRowHeights` (`Sources/AgentViewKit/Thread/TranscriptRowHeights.swift`) keeps for the rows near the view. If the model has no prepared input yet, give it one.
3. Keep the press path as the fallback (a fast click with no hover, keyboard, assistive press and focus).
4. A right-click on a waiting row makes it real, and the real item menu shows.

## Acceptance Criteria

- [ ] At rest, one mouse move into a picture row makes exactly that row real, at the same height (0 pt jump).
- [ ] A list that comes to rest under a still cursor mounts no editor.
- [ ] After a hover, one drag on the row selects text, and ⌘C puts that text on the pasteboard.
- [ ] A right-click on a code block of a row that waits shows "Copy Code Block" in the item menu.
- [ ] A hover mount uses the prepared EditorKit input: no layout of the text on the main thread in the mount.
- [ ] Release flick trace (8 runs, quiet CPU): no number worse than main, and the largest hitch stays at 16.7 ms or less.

## Tests

- [ ] Unit, `Tests/AgentViewKitTests/Thread/TranscriptRestMountTests.swift`: a list at rest under a still cursor mounts 0 editors; one mouse move into a row mounts 1 editor, in that row only. Use `HoverResponderProbe`, `StaticRowHost` and `MovingThread`, with no sleep, poll, retry or clock.
- [ ] Unit: the mount that a hover starts takes a prepared input (count the main-thread text layouts in the mount: 0).
- [ ] Hosted, `IntegrationTests/Tests/IntegrationTests/Thread/TranscriptWaitingRowClickPointerHostedTests.swift`: a hover, then one drag selects text, then ⌘C copies it; a right-click on a code block of a waiting row shows "Copy Code Block".
- [ ] `swift test` in the root passes with 0 issues. IntegrationTests passes in one run, with only the known issues.
- [ ] The parent runs the release flick trace against main.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass. #perf

## Review Findings (2026-11-28 06:10)

> Scope: `review sha 15519a17..ea0f3900` — reviewed the diffs only — lines this change added or modified. 19 file(s) reviewed, 1 not reviewed.

> 1 file(s) not reviewed — no validator matched:
> - `ARCHITECTURE.md` — no validator matches this file

- [x] `Tests/AgentViewKitTests/Helpers/MovingThread.swift:279` `reuse/reuse` — `centerOfView` rebuilds the visible-area computation that `textViewsInView` already performs. It takes the scroll view's clip view, converts its bounds to window coordinates, and reads the rect. The new property does not reuse that step, so the visible rect now has two copies that can drift apart. A near-match the author could have extended is left as a parallel copy. Extract a private `visibleRectInWindow` property from the two lines in `textViewsInView`. Have `textViewsInView` use it for its filter, and have `centerOfView` return `CGPoint(x: visible.midX, y: visible.midY)` from it.
- [x] `Tests/AgentViewKitTests/Thread/StaticRowHost.swift:388` `reuse/reuse` — `moveMouseOverTheText(moves:step:)` duplicates the point-generation and send logic of `moveMouse(over:moves:step:)` in the same class. Both build `(0...moves).map { CGPoint(x: start.x + CGFloat($0) * step, y: start.y) }` and then call `MouseMoves.send`. Only the start point differs. The near-match was not generalized, so the same stepping rule is written twice. Add a private helper such as `sendMouse(from start: CGPoint, moves: Int, step: CGFloat)` that builds the points and calls `MouseMoves.send`. Have both `moveMouse(over:)` and `moveMouseOverTheText(moves:step:)` compute only their start point and call it.
