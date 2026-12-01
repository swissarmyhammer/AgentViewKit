---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8s3mmjxk1pxtc05v8b7qeg3
  text: |-
    Research and decisions (implement step):
    - EditorKit inspector (checkout 88f7ea8) has no secondary, smaller or monospaced text style for a row. The read-only row only has the "secondary when labels are visible" style. The kinds are text, toggle, status, path(s), list, optional, preview, link and some more.
    - Item 4: the ACP ID row is now an EditorKit preview of code with no grammar (`.code(id, language: nil)`, `InspectionField.identifierPreview(of:)`). It is monospaced, it stays the last row in the group with no header, and the read-only editor lets the user select and copy the id. It is not smaller and not grey: EditorKit has no such style. If the gallery shows that this still looks like a main fact, the other permitted choice is to hide the row, or EditorKit must get a secondary-text modifier for a read-only row (new EditorKit work).
    - Item 2: the Background row is `InspectionField.present` text: "Yes" (`InspectionText.background(of:locale:)`, catalog key `inspection.background-run`) only for a background run; else hidden. No transcript-entry inspection has a toggle now.
    - Item 1: the Tool row is `InspectionField.present`: it shows the tool name only when the name is not the title. A nil name also shows no row now (before it showed a dash).
    - Item 3: the Locations row has `.visible { !locations.isEmpty }`, as the Attachments row of a user message.
    - I did not touch `jsonField`, the Input/Output groups or InspectionPreview.swift (card ^g37dktw).
    - Tests: in TranscriptEntryInspectionTests, a new section "The fact rows of a tool call" and two ACP ID tests; the old test `theBackgroundRowOfAToolCallIsAToggle` became `theBackgroundRowOfAToolCallIsAText`. RED: 8 failures for the expected reasons. GREEN: 50 tests in 2 suites pass.
    - Tool friction: the worktree guard refuses Bash commands whose text has "git" in any form, also in paths such as ".../-Users-wballard-github-..." and in `pgrep`.
  timestamp: 2026-12-01T15:30:12.701546+00:00
- actor: claude-code
  id: 01m8s3v31n8q8x71ppwp6qw34n
  text: |-
    ### implement — changed
    - evidence: commit e0d70ef8 on branch worktree-agent-a241b6ef2023b810d; 5 files — Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift, Sources/AgentViewKit/Inspection/InspectionField.swift, Sources/AgentViewKit/Inspection/InspectionText.swift, Sources/AgentViewKit/Resources/Localizable.xcstrings, Tests/AgentViewKitTests/Inspection/TranscriptEntryInspectionTests.swift. RED: 8 expected failures. Full `swift test`: 2305 tests in 286 suites pass, plus 58 tests in 12 suites pass; no warning in the kit sources.
    - open: the gallery item stays unchecked (window run needs a GO). The gallery must show if the ACP ID as monospaced code looks secondary enough; EditorKit has no smaller or grey row style.
    - next: /review.
  timestamp: 2026-12-01T15:33:44.117023+00:00
- actor: claude-code
  id: 01m8s4ahpn660gntd8x1cc91p1
  text: |-
    ### review — clean
    - evidence: review sha e0d70ef8~1..e0d70ef8 — 0 findings (7 validator runs, 0 failed). Not reviewed: Localizable.xcstrings (no validator matches). swift test on merged main 6819f275: 2307 + 58 tests pass.
    - next: The gallery item stays open. It waits for a window run (GO from testudoapp-4f). The task stays in review.
  timestamp: 2026-12-01T15:42:10.645891+00:00
- actor: claude-code
  id: 01m8s6brw0q5g2482jncn78efm
  text: |-
    Item 4 follow-up: the ACP id row is now hidden. The gallery showed that the id as monospaced code was louder than before: it had the normal colour, and in a message inspector it showed alone as a code box with no label. The card permits to hide the row, so no inspection of a transcript entry (tool call, user message, agent message, thought, session message, plan, terminal, compaction) shows it now.

    Removed: `identityGroup`, `InspectionField.identifierPreview`, `InspectionLabel.acpID`, `InspectionLabel.identity`, the `messageID` parameter of `MessageInspection.inspection`, and `SessionEntry.ID.acpID` (only the row used it). Removed the "ACP ID" string from Localizable.xcstrings ("Identity" had no entry). Updated the file header, the doc comments and ARCHITECTURE.md.

    Tests: new `noInspectionOfATranscriptEntryHasAnACPIDRow` (RED before the removal, GREEN after). The layout tests have no `identity.acp-id` now. Deleted the tests that only pinned the id row: preview kind, monospaced code, last field, and the two `wireID?.acpID` tests.

    Also (^g37dktw): the first gallery tool call (call-1, Read Lexer.swift) now has a raw input and a raw output (a string, a number, a Boolean and nested objects), so the gallery shows the Input and Output sections. The gallery count did not change.
  timestamp: 2026-12-01T16:17:47.904270+00:00
- actor: claude-code
  id: 01m8s6c3fgx2ya8k5awje74a5g
  text: |-
    ### implement — changed
    - evidence: 8 files — Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift, InspectionField.swift, InspectionLabel.swift, InspectedClientModel.swift, Resources/Localizable.xcstrings, ARCHITECTURE.md, Tests/AgentViewKitTests/Inspection/TranscriptEntryInspectionTests.swift, ScreenshotTests/Tests/ScreenshotTests/InspectorGalleryFixtures.swift. `swift test`: 2303 tests in 286 suites passed, plus 58 tests in 12 suites passed (was 2307: 5 deleted, 1 added). `swift build --build-tests --package-path ScreenshotTests`: Build complete. Not committed.
    - next: review; the gallery images still wait for a window run (GO).
  timestamp: 2026-12-01T16:17:58.768023+00:00
- actor: claude-code
  id: 01m8s6gc2hk7m037hm70m7a8s9
  text: |-
    ### review — findings
    - evidence: review sha 9542cc06~1..9542cc06 — 1 finding (1 confirmed, 0 refuted): Tests/AgentViewKitTests/Inspection/TranscriptEntryInspectionTests.swift:366 reuse/reuse
    - next: implement — put the list of ten entry inspections in one private helper, and use it in noInspectionOfATranscriptEntryHasASwitch and noInspectionOfATranscriptEntryHasAnACPIDRow. Then review again. The gallery items stay open.
  timestamp: 2026-12-01T16:20:18.641154+00:00
- actor: claude-code
  id: 01m8s73mjk1b3dzq7fyayb6xf2
  text: |-
    ### review — clean
    - evidence: review sha 7dbc04c9~1..7dbc04c9: 0 findings (7 attempted, 0 failed). Commit 7dbc04c9 fixes the 10:18 reuse finding (TranscriptEntryInspectionTests.swift); that item is now checked. Item 4 text now says that the ACP id row is hidden.
    - next: the gallery item stays open; it waits for a window run (GO from testudoapp-4f). The card stays in review.
  timestamp: 2026-12-01T16:30:49.939576+00:00
- actor: claude-code
  id: 01m8sc8fm4hjpd9gn713h9dvvp
  text: |-
    ### gallery — done (2026-12-01)
    - Before (2d39203a) and after (main 0f5ea162 + cards), light and dark, the same pins (EditorKit 90d6e463): `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-AgentViewKit/cb6ea94a-55e6-4196-a95c-8572bfe4fa85/scratchpad/inspector-d227/before/` and `.../inspector-d227/after/` (126 images each, `inspector-*-{light,dark}.png`).
    - After: the tool call shows Title, Kind, Status and Locations only (no Tool row with a dash, no Background switch); no inspection shows the ACP id. The gallery item is met; all items are met and the reviews are clean. The task is done.
  timestamp: 2026-12-01T18:00:51.588424+00:00
position_column: done
position_ordinal: ffffffffe180
title: 'Inspector rows of a tool call and a message: no repeated value, no read-only switch, no empty row, the ACP id at the end'
---
## What
The user's order (Testudo D227, "make a GOOD looking inspector"): inspectors look like Settings panes — labels left, values right, grouped grey sections, no empty rows, no value that repeats its label. Screens: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/inspector-d227/after/crop/` (`Inspector – Wide – Tool Call-dark.png`, `Inspector – Wide – Activity*.png`).

Change `ToolCallEntry.inspection` and the message inspections in `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift`:
1. Title and Tool show the same value (for example "runCode" twice). When the title equals the tool name, show one row only (the Title row; hide the Tool row).
2. The Background row is a read-only switch (`Field(...) { $0.model.backgroundRun != nil }` gives a Bool, which shows as a switch). The user does not want read-only switches in the inspector. Show the row only for a background run, as a text value (for example "Yes"), or as the status token of the run; hide it when the call is not a background run.
3. An empty Locations row shows "—". Hide the row when the call has no location (`InspectionField.present` pattern, as the other rows).
4. The raw ACP id of an entry (`identityGroup`, `InspectionLabel.acpID`) shows as a plain row. Keep it the last row, but in a secondary style (for example a smaller monospaced secondary text), or hide it; the row must not look like a main fact. Use only EditorKit inspector kinds (no AgentViewKit view inside an inspector). Result: the ACP id row is now hidden. The card permitted this choice. The gallery showed the secondary code style louder than a main fact, so no inspection of a transcript entry shows the row.

## Acceptance Criteria
- [x] A tool call whose title equals its tool name shows one row for the name.
- [x] No inspection of a transcript entry shows a switch.
- [x] A tool call with no location shows no Locations row.
- [x] The ACP id row is last and in a secondary style, or hidden.
- [ ] Gallery images before and after, light and dark, of the tool call and message inspectors (the ScreenshotTests gallery; window runs need a GO from testudoapp-4f).

## Tests
- [x] Unit tests in `Tests/AgentViewKitTests/Inspection/` that read the visible rows of the inspection (no source scan): one per item 1–4. RED first.
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #inspector

## Review Findings (2026-12-01 09:40)

> Scope: `review sha e0d70ef8~1..e0d70ef8` — reviewed the diffs only — lines this change added or modified. 4 file(s) reviewed, 1 not reviewed.

> 1 file(s) not reviewed — no validator matched:
> - `Sources/AgentViewKit/Resources/Localizable.xcstrings` — no validator matches this file

review — clean. The engine found 0 findings in commit e0d70ef8. One item stays open: the gallery images. That item waits for a window run.

## Review Findings (2026-12-01 10:18)

> Scope: `review sha 9542cc06~1..9542cc06` — reviewed the diffs only — lines this change added or modified. 6 file(s) reviewed, 6 not reviewed.

> 4 file(s) not reviewed — excluded by an ignore rule:
> - `.kanban/ (from .reviewignore)` — 4 file(s)

> 2 file(s) not reviewed — no validator matched:
> - `ARCHITECTURE.md` — no validator matches this file
> - `Sources/AgentViewKit/Resources/Localizable.xcstrings` — no validator matches this file

- [x] `Tests/AgentViewKitTests/Inspection/TranscriptEntryInspectionTests.swift:366` `reuse/reuse` — The new test copies the list of ten entry inspections that the existing test noInspectionOfATranscriptEntryHasASwitch already builds. The list is repeated in full, so a new entry type must be added in two places. The existing test also uses a helper, kinds(of:), that was not reused for the layout check. Move the ten-inspection list into one private static helper, for example allInspectionLayouts(), or make the layout check take the list as an input. Use that helper in both noInspectionOfATranscriptEntryHasASwitch and noInspectionOfATranscriptEntryHasAnACPIDRow.

## Review Findings (2026-12-01 10:28)

> Scope: `review sha 7dbc04c9~1..7dbc04c9` — reviewed the diffs only — lines this change added or modified. 1 file(s) reviewed, 2 not reviewed.

> 2 file(s) not reviewed — excluded by an ignore rule:
> - `.kanban/ (from .reviewignore)` — 2 file(s)

review — clean. The engine found 0 findings in commit 7dbc04c9. Commit 7dbc04c9 fixes the 10:18 finding: one private list `entryInspectionFields` now serves `noInspectionOfATranscriptEntryHasASwitch` and `noInspectionOfATranscriptEntryHasAnACPIDRow`. One item stays open: the gallery images. That item waits for a window run.