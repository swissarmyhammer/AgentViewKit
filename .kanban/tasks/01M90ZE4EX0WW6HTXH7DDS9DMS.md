---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffffe80
title: The send state of a user message is a symbol at the trailing edge of its header line
---
The user (2026-12-04, with a screenshot of a user message above a thought row and a tool call row): "you need to be consistent -- if the status icons go on the right -- they go on the right". Also the user rule of the same day for state indicators: "do just the icon -- the icon+text is another needless inconsistency".

## What

Today a user message shows its send state ("Sent" with a green check) as a `StatusCaption` (EditorKit `EditorStatusLabel`: symbol and text) on its own line BELOW the message, at the leading edge:
- `Sources/AgentViewKit/Items/UserMessageView.swift`: `sendStateLabel` gives `StatusCaption(status: EditorStatus(entry.sendState), identifier: Self.sendStateIdentifier(for:))` as the accessory of `TranscriptMessageView`.
- `Sources/AgentViewKit/Items/TranscriptMessageView.swift`: `body` puts the accessory below `MessageLayout` in a `VStack`.
- `Sources/AgentViewKit/Items/MessageItemView.swift`: `MessageLayout` shows `MessageHeader(role:)` ("You") and then the content.

A tool call row shows its status as a symbol only, at the trailing edge of its header line (`Sources/AgentViewKit/Items/ToolCallView.swift`: the header `HStack` has the kind symbol, the title, a `Spacer`, `statusGlyph` (`ToolStatusImage`), and the disclosure chevron).

Change: the send state of a user message is the status SYMBOL only, at the trailing edge of the header line of the message ("You" … ✓), as the tool call row does.
- [ ] `MessageLayout` gets a trailing accessory for the header line: `HStack { MessageHeader(role:); Spacer(minLength: editorStyle.spacing.s); accessory }`. `TranscriptMessageView` passes its accessory there and no longer puts it below the message. `UserMessageView` gives the symbol of `EditorStatus(entry.sendState)` (`EditorSymbolImage` with the symbol, tone and live effect of the status), with the status label and detail as its `.help` and its accessibility label, and the same identifier `UserMessageView.sendStateIdentifier(for:)`. A failed send keeps its error tone.
- [ ] The flat form of a moving row draws the same layout: `Sources/AgentViewKit/Thread/TranscriptRowChrome.swift` `message(role:blocks:sendState:hasActions:)` no longer stacks a `.sendState` caption line below the message; the send state is part of the header line. The chrome line `TranscriptChromeLine.messageHeader(MessageRole)` (declared in `Sources/AgentViewKit/Thread/TranscriptRowNode.swift`) carries the send state (for example `.messageHeader(MessageRole, SendState?)`), its height comes from `Sources/AgentViewKit/Thread/TranscriptRowMetrics.swift` (`.messageHeader`, `.sendState(SendState)`), and `Sources/AgentViewKit/Thread/TranscriptFlatRow.swift` (`view`, `pictureView`, `hasPicture(in:)`, the accessibility text) draws the header line with the symbol at its trailing edge.
- [ ] Update the doc comments of the changed views (ASD-STE100), and the doc comment of `StatusCaption` (`Sources/AgentViewKit/Items/StatusCaption.swift`), which names the send state as one of its users.
- [ ] Update the gallery images that show a user message (the `ScreenshotTests` package), in light and dark, and look at them.

Size note: the change touches 7 small source files (a few lines in each). It stays one card, because the flat form must mirror the real row: `theFlatRowIsNearTheRealRow` fails when only one of them changes.

## Acceptance Criteria

- [ ] In a laid-out user message, the frame of the element `UserMessageView.sendStateIdentifier(for:)` has the same midY as the header element `MessageHeader.roleIdentifier` (within 0.5 pt), and its maxX is at the trailing edge of the message content (within 0.5 pt).
- [ ] The row shows no text "Sent"; the element of the send state has the accessibility label of the status ("Sent", "Sending", "Failed" as `EditorStatus` gives it) and the same text as its help tag.
- [ ] The send state takes no line of its own: the fitting height of a `UserMessageView` with a send state equals the fitting height of an `AssistantMessageView` with the same one-line text and no footer, within 0.5 pt.
- [ ] The flat form of a user message stays near the real row: `TranscriptFlatRowTests.theFlatRowIsNearTheRealRow` passes for the message rows, and the chrome height of the row equals the height of the real row.

## Tests

- [ ] Add `Tests/AgentViewKitTests/Items/UserMessageSendStateTests.swift`: lay out `UserMessageView` of a sent, a sending and a failed entry with `ControlProbe.host(_:size:_:)` (a window that is never ordered in) and check the first three criteria from the accessibility frames, the labels and the fitting heights. It fails before the change (the send state is below the header, at the leading edge, with text).
- [ ] Run `swift test --filter "UserMessageSendStateTests|TranscriptFlatRowTests|TranscriptRowHeights|TranscriptChromePictureTests"` at the root: all pass. Then the root `swift test`: all pass.
- [ ] Update and run the hosted tests that read the send state frame: `IntegrationTests/Tests/IntegrationTests/Thread/ConversationShortListHostedTests.swift`, `IntegrationTests/Tests/IntegrationTests/Commands/AgentItemFocusHostedTests.swift`, `IntegrationTests/Tests/IntegrationTests/Input/ComposerSessionModelHostedTests.swift` (`swift test --package-path IntegrationTests --filter ...`): they pass.
- [ ] Run the review gallery (`swift test` in `ScreenshotTests/`): it passes and writes the new images.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.