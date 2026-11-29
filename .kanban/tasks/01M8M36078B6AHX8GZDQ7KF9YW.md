---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8m3gfcjzes86hmxjeay7dpf
  text: |-
    Research done.
    - EditorKit (0feadbcc) `PreviewValue` has `.diff(UnifiedDiff)`, `.code(String, language:)`, `.text`, `.markdown`. `LanguageID.json` exists. So all previews are possible.
    - EditorKit has no "small" text style for a field. The ACP ID goes in a last group with a hidden header, as a selectable text.
    - `AnyField` keeps the value private; tests read keys, kinds and `isVisible` (`@testable import EditorInspector`). Values come from small AVK helpers that the get blocks call.
    - Usage contract (coordinator): `_meta["sah/turnUsage"]` = {model, slot, effort, inputTokens, cachedTokens, outputTokens, firstTokenMs, decodeMs, durationMs}. It reaches `AgentMessageEntry.meta` only through a whole `agent_message` update (chunk meta is dropped in FoundationModelsACP).
    - ToolCallEntry has `backgroundRun: String?` (completion token).
    - Empty agent message row: no hide mechanism exists. Plan: a zero-height row (keep positions), spacing only between rows with height, and an empty view in the static and the live path.
    - Hosted tests use the row ids message.text, message.send-state, plan.steps, tool-call.title/status/locations, time.*. These ids stay.
  timestamp: 2026-11-29T16:51:44.146109+00:00
- actor: claude-code
  id: 01m8m3z36zx3wr3a54b34bx9c8
  text: |-
    Inspections landed (TDD): RED was a compile failure (no TurnUsage, InspectionPreview, progress, sender, attachments); GREEN is 37 tests in TranscriptEntryInspectionTests and TurnUsageTests.
    - New files: Inspection/TurnUsage.swift (the one decode of `sah/turnUsage`), InspectionPreview.swift, InspectionField.swift (rows that show only with a value), GenerationInspection.swift.
    - Tokens/s is rounded to tenths in TurnUsage, because EditorKit's floating-point number row has no format with a fixed number of digits.
    - First Token uses a units style down to the millisecond; the Generation Duration uses the line style of the thread.
    - The ACP ID is the last group (`identity`, header hidden), a selectable text. ErrorEntry and UnknownEntry have no ACP id, so they have no such row.
    - Catalog: 18 new keys; "Message Id" removed (no user left).
    Next: the empty agent message row.
  timestamp: 2026-11-29T16:59:43.199369+00:00
- actor: claude-code
  id: 01m8m4crh23svcqnr2s1eax2jc
  text: |-
    Empty agent message row landed (TDD; RED was a compile failure, no `drawsNoRow`).
    - `TranscriptEntry.drawsNoRow` (TranscriptRowContent.swift): an agent message whose shown blocks are only white-space text. The check stops at the first character that is not white space.
    - Row kind `.blank` -> chrome rule height zero (exact height from data); `TranscriptNoRow` modifier in TranscriptRowElement draws no view; `TranscriptRowGeometry` adds no spacing for a row of zero height. Positions stay the same for each consumer.
    - Replay tests: a usage message with a new id draws no row and keeps the usage; a usage message with the id of the last message keeps its text (FoundationModelsACP keeps the content when it is omitted).
    - Follow-up card ^gbm39df: minimap tick and Copy Thread for such a message.
    - Not run (forbidden here): IntegrationTests. The hosted rows message.text and plan.steps keep their ids; message.text is now a preview row, so its spoken value is the rendered Markdown.

    ### implement — changed
    - evidence: `swift test`: 2221 tests in 274 suites passed, 58 tests in 12 suites passed, zero warnings
    - next: review
  timestamp: 2026-11-29T17:07:11.010478+00:00
position_column: doing
position_ordinal: '80'
title: Strong inspections of the transcript entries
---
## What

Make the inspections of the transcript entries strong, in the Mac HIG style: short labelled facts in groups, no prose. File: `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift`. Use EditorKit inspector kinds only (`Field`, `FieldGroup`, `DisplayField`, `PreviewValue`).

- Tool Call: keep Title, Tool, Kind, Status, Locations and the time group. Add Background (from `backgroundRun`). Add an Input group (the raw input as JSON code, pretty printed). Add an Output group (the content: a diff as a diff preview, text as text, Markdown as a Markdown preview) and a Raw Output field (JSON code).
- User message: Attachments (path chips, `InspectionPath`), From (the `_meta.sah.message` sender), Send State, Sent time, and the text as a Markdown preview.
- Agent message and Thought: the text as a Markdown preview, Started and Duration.
- Plan: the steps with their status, and Progress ("n of m").
- The ACP ID (message id or tool call id) is the last field of each inspection.
- Generation group on the agent message: from `_meta["sah/turnUsage"]` = {model, slot, effort, inputTokens, cachedTokens, outputTokens, firstTokenMs, decodeMs, durationMs}. Rows: Model, Slot, Effort, Tokens In, Cached Tokens, Tokens Out, First Token, Duration, Tokens/s (outputTokens / (decodeMs / 1000)). Hide each row whose value is absent. Hide the group when the key is absent. One small type decodes the keys.
- An agent message entry whose text is empty or only whitespace shows no row in the transcript.

## Acceptance Criteria

- [ ] Each field above is present, in order, with the correct kind.
- [ ] The ACP ID is the last field of each inspection.
- [ ] The Generation group shows no row when the meta has no `sah/turnUsage`.
- [ ] Tokens/s is hidden when outputTokens or decodeMs is absent, or decodeMs is 0.
- [ ] An empty agent message shows no transcript row.
- [ ] `swift test` is green, with zero new warnings.

## Tests

- Behavior tests in `Tests/AgentViewKitTests/Inspection/` (fields, kinds, order, values, visibility).
- A behavior test of the transcript rows for an empty agent message.

## Workflow

- TDD: failing test first, then the code. Headless `swift test` only.