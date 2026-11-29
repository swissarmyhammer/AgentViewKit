---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8ktt0pb1sfrdfmwvhrnnf98
  text: |-
    ### review — clean
    - evidence: review sha ba5b69e9~1..ba5b69e9; 3 files reviewed; 0 findings, 0 confirmed, 0 refuted (7 attempted, 0 failed).
    - next: none. The card moved to done.
  timestamp: 2026-11-29T14:19:39.595515+00:00
position_column: done
position_ordinal: ffffffffcb80
title: The list jumps up when a flick from the bottom comes to rest
---
## What
User report (2026-11-29): in the app, when the user scrolls to the end, the list randomly bounces up. Rule from the user: when the user stops a scroll, the list must stay where it is.

Evidence from the real-scroll traces (scratchpad `ab-rest-r1..r6.json`, main 67cd3205; also `ab-virt-r1..r4.json`, 95627ced):
- The driver starts the first flick at the bottom (offset y 51320, document height 52245). The flick moves 2947 pt, to y 48373, at a speed of 0.1 pt per frame.
- In the first frame of rest after that flick, the offset goes to 48135: a jump of 238 pt up in one frame, with no flick event. The document height does not change. The jump is the same in each run (same size, same frame).
- The other 5 flicks end with no jump. Thus the jump comes once, at the first rest after the list leaves the bottom, when the list was pinned to the bottom at the start of the flick.
- Earlier traces (`static-static4-r*.json`, 192 pt; `ekm-*`, 16-32 pt) show smaller jumps of the same type.

Code that can move the list at rest (to examine first):
- `Sources/AgentViewKit/Thread/ConversationView.swift` `ConversationScrollPositionBinding`: while the rows move (`holdsWrites`), the writes of the scroll view evaluate no body. When the motion ends, the modifier gives the scroll view a binding with the last position that it wrote. If that position holds a view id, SwiftUI can apply it as a scroll to the row (the row top to the top edge).
- `ConversationFollowAnchor` (`defaultScrollAnchor(.bottom, for: .sizeChanges)` while pinned) together with the swap of static rows to real rows at rest (`TranscriptRowMotion`, `TranscriptStaticRowHeights`).
- `ScrollAnchorManager.noteVisible`, `requestScrollToBottom()`, `returnToBottom()` (card ^6cqgyfz), `ConversationLayout.releaseBottomEdge`.

Find which path moves the offset at rest, and remove the move, in SwiftUI (no AppKit, user rule).

## Acceptance Criteria
- [ ] The path that moves the list at rest is found and written in the card.
- [ ] After a scroll of the user ends, the offset of the list does not change, unless new content comes while the list is pinned to the bottom.
- [ ] A real-scroll trace of the flick set shows no offset change in the frames of rest (each flick end, including the first flick from the bottom).
- [ ] Follow-the-bottom for streamed content and the first scroll to the bottom keep their behavior (existing tests stay green).

## Tests
- [ ] A test that fails before the fix and passes after: a unit test in `Tests/AgentViewKitTests/Thread/` of the part that writes the position at rest, or a hosted test in `IntegrationTests/Tests/IntegrationTests/Thread/` that moves the clip view of the list (the user offset), ends the motion, and requires the same offset after the rest update. No sleep, poll, retry or clock.
- [ ] `swift test` and `swift test --package-path IntegrationTests` pass.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #perf #bug