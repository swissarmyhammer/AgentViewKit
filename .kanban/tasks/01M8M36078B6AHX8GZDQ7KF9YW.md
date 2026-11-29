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
- actor: claude-code
  id: 01m8m4tgt4q2m03s20wzdeyr44
  text: |-
    ### review — findings
    - evidence: review sha 37961355..11c78d21; 6 findings (6 confirmed, 4 refuted) — Sources/AgentViewKit/Inspection/InspectionField.swift:23, :36, :49, :62; Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift:154, :279
    - next: implement the 6 open findings in the Review Findings section (2026-11-29 11:08). The task stays in review.
  timestamp: 2026-11-29T17:14:41.860747+00:00
- actor: claude-code
  id: 01m8m55apbvw1t8y55h34r8t22
  text: |-
    Review findings (2026-11-29 11:08) worked.
    - InspectionField: the four typed present(_:_:) rows are now thin wrappers. They forward to one private generic present(_:placeholder:_:field:). The generic helper must take the Field initializer as a parameter, because EditorKit picks the field kind through constrained public Field inits; the init that takes a kind is internal to EditorInspector.
    - ToolCallEntry: a private jsonField(_:_:) builds the Raw Input and the Raw Output rows.
    - startedField is now fileprivate startedField(_ label:). The time groups give InspectionLabel.started, and the Sent row of a user message gives its own "Sent" label.
    - No test changed. Behavior is the same.
    - Tool friction: "move task" and "update task" return the whole board plan (about 190k characters), so the output overflows to a file each time.
  timestamp: 2026-11-29T17:20:36.043649+00:00
- actor: claude-code
  id: 01m8m55ctwgr2s6j2gf0x6gxr9
  text: |-
    ### implement — changed
    - evidence: 2 files — Sources/AgentViewKit/Inspection/InspectionField.swift, Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift. swift test: 2221 tests in 274 suites passed, 58 tests in 12 suites passed, 0 failures, 0 compiler warnings (the known llbuild "missing creator" note for the mlx bundle only). 6 of 6 findings ticked.
    - next: review
  timestamp: 2026-11-29T17:20:38.236285+00:00
- actor: claude-code
  id: 01m8m5a8ar66wn89f7jhkykv1s
  text: |-
    ### review — clean
    - evidence: review sha 11c78d21..9c1d344c; counts findings 0, confirmed 0, refuted 0, attempted 7, failed 0; 2 source files reviewed; 2 .kanban files excluded by .reviewignore. The 6 prior findings are checked.
    - next: none. The task is in done.
  timestamp: 2026-11-29T17:23:17.464862+00:00
position_column: done
position_ordinal: ffffffffcd80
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

## Review Findings (2026-11-29 11:08)

> Scope: `review sha 37961355..11c78d21` — reviewed the diffs only — lines this change added or modified. 17 file(s) reviewed, 6 not reviewed.

> 4 file(s) not reviewed — excluded by an ignore rule:
> - `.kanban/ (from .reviewignore)` — 4 file(s)

> 2 file(s) not reviewed — no validator matched:
> - `ARCHITECTURE.md` — no validator matches this file
> - `Sources/AgentViewKit/Resources/Localizable.xcstrings` — no validator matches this file

- [x] `Sources/AgentViewKit/Inspection/InspectionField.swift:23` `duplication/duplication` — The four overloads of present(_:_:) have the same body. Each one wraps the value in a Field, falls back to a placeholder, and hides the row when the value is nil. Only the value type and the placeholder differ. A fix to one overload must be copied to the others by hand, and the copies can drift apart. Write one generic present(_:placeholder:_:) that takes the value type V and the placeholder as parameters. Keep the four call sites, or give each a thin named wrapper, so the body exists in one place.
- [x] `Sources/AgentViewKit/Inspection/InspectionField.swift:36` `duplication/duplication` — This Int overload of present(_:_:) repeats the body of the String overload (line 23). The only difference is the placeholder value and the type. Replace the overloads with one generic helper that takes the placeholder as a parameter, as described for line 23.
- [x] `Sources/AgentViewKit/Inspection/InspectionField.swift:49` `duplication/duplication` — This Double overload of present(_:_:) repeats the body of the String overload (line 23). The only difference is the placeholder value and the type. Replace the overloads with one generic helper that takes the placeholder as a parameter, as described for line 23.
- [x] `Sources/AgentViewKit/Inspection/InspectionField.swift:62` `duplication/duplication` — This PreviewValue overload of present(_:_:) repeats the body of the String overload (line 23). The only difference is the placeholder value and the type. Replace the overloads with one generic helper that takes the placeholder as a parameter, as described for line 23.
- [x] `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift:154` `duplication/duplication` — The Raw Output row repeats the pattern of the Raw Input row. Both wrap an optional JSON value in InspectionField.present and then map it through InspectionPreview.json. Only the label and the source property differ. A change to the JSON preview rule must be made in both rows. Add a small helper, such as a JSON row builder that takes a label and a `(Object) -> JSONValue?` accessor, and use it for both Raw Input and Raw Output.
- [x] `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift:279` `duplication/duplication` — The Sent row in the UserMessageEntry inspection repeats the Started row built in startedField. Both show timing.startedAt with EntryTimingView.startStyle. Only the label differs. A change to the format or the value must be made in both places. Give startedField a label parameter, or extract a shared builder that takes the label and reuse it for the Sent row. Keep the Sent label as its own argument.
