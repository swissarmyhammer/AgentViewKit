---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd680
title: 'Paths: the Working Directory row of an inspector shows the icon and the whole path as wrapped text (inspector-terminal-narrow-one)'
---
The place the user named: the gallery image `inspector-terminal-narrow-one` (240 pt panel, `ScreenshotTests/Tests/ScreenshotTests/InspectorGallery.swift:30,176-190`; fixture cwd `/Users/preview/Developer/Parser`, `InspectorGalleryFixtures.swift:44-46,61`). The same row is in `inspector-terminal-narrow-two`, `inspector-session-narrow-one` and `inspector-session-narrow-two`.

## Where

- Kit: `Sources/AgentViewKit/Inspection/InspectionPath.swift:93-99` (`workingDirectory`), used by the terminal (`Inspection/TranscriptEntries+Inspectable.swift:243`) and the session (`Inspection/ClientModels+Inspectable.swift:65`). The field is a `URL`, so EditorInspector draws it.
- Cause, in EditorKit: `EditorKit/Sources/EditorInspector/FieldPathValue.swift:25-36`. When the whole chip does not fit the row, the row shows the chip squeezed to its symbol AND the whole path beside it as `Text` that wraps (`.fixedSize(horizontal: false, vertical: true)`). Its comment says so on purpose: "shows the whole path beside it as text that wraps, never cut".

## What shows today

In a narrow panel with visible field names: a small circle with the folder symbol, then `/Users/preview/Developer/Parser` as plain text on two or more lines. It does not look like a path chip. In the same inspector the paths rows (Locations of a tool call, Additional Directories of a session, Attachments of a user message: `EditorKit/Sources/EditorInspector/FieldPathChips.swift:36-58`) do the opposite: each chip drops its folder, then its name, and no text shows beside it. So one inspector has two rules.

## What it should be

The row is the path chip alone. With room: icon, name, folder. With less room: icon and name. With no room for the name: the icon alone. The whole path is the tooltip and the accessibility value. No path text beside the chip, no wrap. The single path row and the paths rows follow the same rule.

## Work

- EditorKit owns `FieldPathValue`. This repository does not change EditorKit: report the change to the coordinator as an EditorKit request (remove the text branch of `FieldPathValue`, keep the `ViewThatFits` of the chip).
- Here: move the EditorKit pin, record the four images again, and update the doc comments that describe the row (`InspectionPath.swift:5-15`, `ClientModels+Inspectable.swift:26-28`, `TranscriptEntries+Inspectable.swift:34-37`).

## Test that proves it

`IntegrationTests/Tests/IntegrationTests/Inspection/ClientModelInspectionHostedTests.swift` (beside `theWorkingDirectoryRowOfATerminalShowsItsFolder`, line 225): host the terminal inspector and the session inspector at 240 pt with `.inspectorFieldLabels(.visible)` and a long folder; the Working Directory row holds one path chip whose accessibility value is the whole path, the row holds no static text with the path, and the row is one chip high. The same check at 640 pt finds the name and the folder in the chip.

#paths #inspector #cross-repo