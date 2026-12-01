---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: 'Inspector raw input and output of a tool call: a section title and the code colors of the chat'
---
## What
The user's order (Testudo D227, "make a GOOD looking inspector"). Screen: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/inspector-d227/after/crop/Inspector – Wide – Tool Call-dark.png`.

The Raw Input and Raw Output rows of `ToolCallEntry.inspection` (`jsonField` in `Sources/AgentViewKit/Inspection/TranscriptEntries+Inspectable.swift`, `InspectionPreview.json` in `Sources/AgentViewKit/Inspection/InspectionPreview.swift`) show pretty-printed JSON in EditorKit's preview. Keep them, but:
1. Give them a clear section title (the group header "Input" / "Output" with a row label "Raw Input" repeats; one clear title for each section).
2. The string color in dark mode is a loud red. Use the syntax colors of the code blocks of the chat (find how the chat colors a code block, for example the EditorKit highlight theme that AVK's code block uses, and give the preview the same theme or language). If the color comes from EditorKit and AVK cannot set it, write the exact EditorKit place on this card and send the request to editorkit-8f.

## Acceptance Criteria
- [ ] Each raw JSON section has one clear title, with no repeated label.
- [ ] The JSON strings use the colors of a chat code block in light and dark.
- [ ] Gallery images before and after, light and dark, of the tool call inspector (the ScreenshotTests gallery; window runs need a GO from testudoapp-4f).

## Tests
- [ ] A unit test in `Tests/AgentViewKitTests/Inspection/` that reads the preview value of the raw rows (its language or theme), and its row label (no source scan). RED first.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #inspector