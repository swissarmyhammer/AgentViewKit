---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: 'PerformanceTests/Package.resolved pins EditorKit too: move it with every pin'
---
The pin to a7207280 (c6bae3be / 30db245e) moved the root, IntegrationTests and ScreenshotTests Package.resolved but missed PerformanceTests/Package.resolved. Move it with the next pin and add it to the checklist of a pin step (four resolved files). #editorkit #pin