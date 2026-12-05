---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xx62f8s1c9aaz2adkmbsa
  text: 'Research: `floatingGlassAction(glassID:identifier:)` sets `.editorButtonBorderShape(.capsule)` in the environment. An inner environment value wins, so the pill cannot set the circle outside that modifier. Plan: give `floatingGlassAction` a shape parameter (default `.capsule`, so the suggestion chips do not change). The focus ring of `agentControlScope` follows the shape that the EditorKit bezel tells the scope (default corners `.control`), so a circle bezel also gives a circle ring. `circleAction(identifier:)` in Theme/CircleAction.swift is the same look for bar buttons. The Load Earlier row keeps `.frame(maxWidth: .infinity)`, so the button stays at the center of the row.'
  timestamp: 2026-12-05T11:02:25.615104+00:00
- actor: claude-code
  id: 01m92ymskvajq6fbv1a6cmx8a8
  text: 'User decision (2026-12-05) for the scroll pill: with no new rows, the pill shows only the down arrow. With new rows, it shows the arrow and the number only (for example "↓ 3"), not "3 new". The text "3 new" is the help tag and the accessibility label. The subtask "ask the user first" for the pill count is now decided: do it this way.'
  timestamp: 2026-12-05T11:15:19.291212+00:00
- actor: claude-code
  id: 01m92ypv1t8t3f4n8n3shm2jtt
  text: 'User decision (relayed by the coordinator, 2026-12-05) for the "not sure" subtask: with no new rows, the pill shows only the down arrow. With new rows, the pill shows the arrow and the number only ("↓ 3"), not "3 new". "3 new" is the tooltip and the accessibility label. This subtask is now in scope, with a test, in the same commit.'
  timestamp: 2026-12-05T11:16:26.298531+00:00
position_column: doing
position_ordinal: '8680'
title: 'Thread list: the Load Earlier button and the scroll pill show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. The title is the tooltip (`.help`) and the accessibility label.

## What

Current look: the row at the top of a long list shows the button "Load Earlier" with an icon and a caption. The floating pill above the composer shows an arrow and "Scroll to Bottom", or the arrow and "N new" (gallery image `floating-controls-light.png` of `GlassSnapshotTests`, and `screens/scrolled-light.png`).

- [ ] `Sources/AgentViewKit/Thread/ConversationView.swift`, the `loadEarlierRow` property: the "Load Earlier" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `ConversationLayout.loadEarlierIdentifier`, the trait `.causesPageTurn` and the accessibility scroll action.
- [ ] `Sources/AgentViewKit/Thread/ScrollToBottomPill.swift`, `ScrollToBottomPill.body`: with no new item (`newItemCount == 0`), the pill shows only its symbol (`ScrollToBottomPill.symbolName`), as a circle of floating glass. "Scroll to Bottom" is the tooltip and the accessibility label. Keep `ScrollToBottomPill.identifier` and the glass id `FloatingGlassID.scrollPill`. `floatingGlassAction(glassID:identifier:)` in `Sources/AgentViewKit/Theme/FloatingGlassAction.swift` sets a capsule shape; an icon-only button in the action look draws a circle, so check the shape and the focus ring.
- [ ] Not sure, ask the user before you do this subtask: the pill with new items shows "N new". The count is data that changes, not a fixed title, so this card keeps the caption for `newItemCount > 0`. If the user wants the icon alone here too, the count goes to the tooltip and the accessibility label (`ScrollToBottomPill.title(newItemCount:)`).
- [ ] Update the doc comments of `ScrollToBottomPill` and of `loadEarlierRow`.

Leave out the suggestion chips of `Sources/AgentViewKit/Input/SuggestionsView.swift`: the caption of a chip is the text that a press puts in the composer, so it is content.

## Acceptance Criteria

- [ ] The Load Earlier button shows only its icon in a wide list, and its accessibility label is "Load Earlier".
- [ ] The pill with no new item shows only its icon, and its accessibility label is "Scroll to Bottom".
- [ ] The pill with new items shows what the user decided (the default of this card: the icon and "N new").
- [ ] A press on each control does what it did before. The pill keeps its place and its glass morph.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Thread/ScrollToBottomPillIconOnlyTests.swift`: lay out `ScrollToBottomPill(newItemCount: 0) {}` in a `FloatingGlassContainer` with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `ScrollToBottomPill.identifier` has the same width as the frame of a reference `EditorButton` with the same symbol, `look: .action` and `.editorButtonCaptions(.hidden)`, and its accessibility label is "Scroll to Bottom". This fails before the change.
- [ ] The same file: `ScrollToBottomPill(newItemCount: 3) {}` has the label "3 new".
- [ ] `Tests/AgentViewKitTests/Thread/ConversationLayoutTests.swift` or a new test in `Tests/AgentViewKitTests/Thread`: lay out a `ConversationView` of a session with more entries than one page. The frame of `ConversationLayout.loadEarlierIdentifier` has the icon-only width, and its label is "Load Earlier".
- [ ] `ConversationPillDrawTests.swift` and `ConversationPillMountTests.swift` stay green. No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images `floating-controls` (`ScreenshotTests/Tests/ScreenshotTests/GlassSnapshotTests.swift`) and the `scrolled` review screen, and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first. Run `swift test --filter Conversation` and `swift test --filter ScrollToBottomPill`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.