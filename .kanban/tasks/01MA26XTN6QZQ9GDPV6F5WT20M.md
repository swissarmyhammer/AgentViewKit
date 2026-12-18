---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffef80
title: Move the EditorKit pin to the revision that drops the SwiftTreeSitter 0.25.0 requirement (a7207280 carries it)
---
EditorKit and FoundationModelsCodeContext require swifttreesitter 0.25.0 exact, a tag that no longer exists on ChimeHQ/SwiftTreeSitter; both move to revision 08ef81eb. Waits for EditorKit's new main sha from the coordinator. Move root, IntegrationTests, ScreenshotTests, PerformanceTests Package.resolved in one step (resolve, not update), build, unit, a hosted run in pieces <= 600 s on m5u1, push. #editorkit #pin