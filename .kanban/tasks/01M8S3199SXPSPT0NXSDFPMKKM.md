---
assignees:
- claude-code
position_column: todo
position_ordinal: '80'
title: 'Inspector rows of a tool call and a message: no repeated value, no read-only switch, no empty row, the ACP id at the end'
---
## What
The user's order (Testudo D227, "make a GOOD looking inspector"): inspectors look like Settings panes — labels left, values right, grouped grey sections, no empty rows, no value that repeats its label. Screens: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/inspector-d227/after/crop/` (`Inspector – Wide – Tool Call-dark.png`, `Inspector – Wide – Activity*.png`).

Change `ToolCallEntry.inspection` and the message inspections in `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift`:
1. Title and Tool show the same value (for example "runCode" twice). When the title equals the tool name, show one row only (the Title row; hide the Tool row).
2. The Background row is a read-only switch (`Field(...) { $0.model.backgroundRun != nil }` gives a Bool, which shows as a switch). The user does not want read-only switches in the inspector. Show the row only for a background run, as a text value (for example "Yes"), or as the status token of the run; hide it when the call is not a background run.
3. An empty Locations row shows "—". Hide the row when the call has no location (`InspectionField.present` pattern, as the other rows).
4. The raw ACP id of an entry (`identityGroup`, `InspectionLabel.acpID`) shows as a plain row. Keep it the last row, but in a secondary style (for example a smaller monospaced secondary text), or hide it; the row must not look like a main fact. Use only EditorKit inspector kinds (no AgentViewKit view inside an inspector).

## Acceptance Criteria
- [ ] A tool call whose title equals its tool name shows one row for the name.
- [ ] No inspection of a transcript entry shows a switch.
- [ ] A tool call with no location shows no Locations row.
- [ ] The ACP id row is last and in a secondary style, or hidden.
- [ ] Gallery images before and after, light and dark, of the tool call and message inspectors (the ScreenshotTests gallery; window runs need a GO from testudoapp-4f).

## Tests
- [ ] Unit tests in `Tests/AgentViewKitTests/Inspection/` that read the visible rows of the inspection (no source scan): one per item 1–4. RED first.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #inspector