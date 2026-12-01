---
assignees:
- claude-code
position_column: doing
position_ordinal: '8480'
title: Find and cut the views that each scroll step makes SwiftUI update in ConversationView
---
## What
Follow-up of ^tkd007j. The real-app bench of Testudo (AVK 8a124461, EditorKit c3bb015c, 2026-12-01) shows that the largest cost left in a flick is the SwiftUI graph update after each scroll step: `GraphHost.flushTransactions` about 533 ms and `ScrollViewCommitMutation.apply` 186 ms over 7 flicks, with no kit frames below them. Traces: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/realapp-scroll/after-ek/` (`logs/ms-r3-top.txt`).

A possible cause: views in `Sources/AgentViewKit/Thread/ConversationView.swift` and the row views (`TranscriptRowElement.swift`, `TranscriptRowStack.swift`, `TranscriptStaticRow.swift`) that read the scroll offset, the scroll geometry or the rows in view (`onScrollGeometryChange`, `onGeometryChange`, `ScrollPosition`, `visibleIDs`, `ScrollAnchorManager` values) in a body. Each such read makes the view update at each scroll step.

Steps:
1. List each read of scroll offset, scroll geometry, `ScrollPosition` and `ScrollAnchorManager` state in a body or in a geometry action of the thread views, and what each read changes.
2. Count the body evaluations of each such view over N scroll steps at rest-free motion with the existing counters (`BodyEvaluationCounter`, see `Tests/AgentViewKitTests/Thread/TranscriptFlickWorkTests.swift`). A count that grows with N shows a view that each scroll step updates.
3. For each view whose count grows with N and that does not need to: move the read out of the body (for example into an `@ObservationIgnored` value or a geometry action that writes only on a change of a coarse value).

## Acceptance Criteria
- [ ] A list on this card of each view that each scroll step updates, with its count over N steps.
- [ ] For each view that does not need the update: its count over N steps does not grow with N.
- [ ] The scroll behavior does not change: all existing tests pass.

## Tests
- [ ] A test for each fixed view in `Tests/AgentViewKitTests/Thread/` that counts its body evaluations over N scroll steps and fails before the fix.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.
- No window run and no bench run without a START/GO from testudoapp-4f. The acceptance measure is the Testudo real-app runner. #scroll-perf