---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: 'ConversationView.swift: remove the duplicate counter keys and the copied follow rule'
---
## What
A whole-file code-hygiene review of `Sources/AgentViewKit/Thread/ConversationView.swift` (2026-12-01 01:35, after the merge of ^d0c0552) found these problems in code that was there before. Fix them in that file and in `Sources/AgentViewKit/Infrastructure/ScrollAnchorManager.swift`:

- [ ] `listCounterKey(for:)` (line 46), `offsetCounterKey(for:)` (line 60) and `positionCounterKey(for:)` (line 74) have the same body, with a different prefix only. Make one helper, for example `static func counterKey(prefix: String, for anchors: ScrollAnchorManager) -> String`, and use it.
- [ ] `ConversationPill.buttonCounterKey(for:)` (line 1460) repeats `ConversationPill.counterKey(for:)` (line 1451). Use the same prefix helper.
- [ ] The follow rule `anchors.isPinnedToBottom && anchors.anchorID == nil` is in `returnToBottom(from:to:)` (line 1035) and in `ConversationFollowAnchor.body` (line 1790). Move it into one `ScrollAnchorManager` property, for example `followsBottom`, and read it in the two places.
- [ ] `contentHeight` (line 1530) is assigned and never read. Remove it, or use it.

## Acceptance Criteria
- [ ] `review file Sources/AgentViewKit/Thread/ConversationView.swift` with the code-hygiene validators gives 0 findings.
- [ ] The behavior does not change: all existing tests pass.

## Tests
- [ ] A test of `ScrollAnchorManager.followsBottom`: true only while pinned with no anchor id, in `Tests/AgentViewKitTests/`.
- [ ] `swift test`: green, no warnings.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.
#cleanup