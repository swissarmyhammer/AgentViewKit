---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffeb80
title: 'No test reads or measures pixels (EditorKit style.md rule 9): replace the picture-reading tests with structural ones'
---
The user's rule (EditorKit style.md rule 9, 2026-10-31): screenshots only from real windows for a person; never ImageRenderer or an offscreen bitmap; no test reads or measures pixels; no reference images. Decision (coordinator): (1) nothing NEW reads pixels: FileTypeIconHostedTests and FileTypeIconTests are replaced with structural tests in lane 17's push; the gauge's tests in lane 18. (2) This card = the audit of the older files (a grep found 26 in Tests/AgentViewKitTests, 18 in IntegrationTests/Tests, 6 in ScreenshotTests (gallery: fine); PerformanceTests hits are the word "pixel" in data, check): NOT ahead of other work. When its lane runs: classify each file (only mentions the word / renders offscreen and reads pixels), REPORT THE COUNT FIRST to the coordinator, then replace the second kind with structural checks (layout rects, view tree, resolved colours, trims), deleting tests that cannot be structural, with the reason. #tests