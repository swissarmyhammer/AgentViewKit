---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9hysd035eyry494hmm2wdpm
  text: ^zs51pw4 removes this tooltip. In its implement step (not committed yet), `.help("Show in the inspector")` in Sources/AgentViewKit/Attachments/AttachmentView.swift (InspectorSelectable) became the accessibility hint "Shows the file in the inspector.", with the test NoTooltipTests/theViewOfAFileHasTheInspectorHint. Close this card as a duplicate when ^zs51pw4 merges.
  timestamp: 2026-12-11T07:06:26.691256+00:00
- actor: claude-code
  id: 01m9jh394es5y50z5x3tztshzx
  text: 'Closed as NOT NEEDED: "Show in the inspector" names what the control does. By the tooltip decision of 2026-12-11 06:25 (DECISIONS.md) it is not help text. The tooltip stays.'
  timestamp: 2026-12-11T12:26:24.782496+00:00
position_column: done
position_ordinal: ffffffffffbc80
title: Remove the tooltip "Show in the inspector" from AttachmentView
---
`.help("Show in the inspector")` in Sources/AgentViewKit/Attachments/AttachmentView.swift breaks the user's no-tooltip rule (no help text in the UI). Found in the ^gjkm73w implement step. Check if ^zs51pw4 (remove the 20 tooltips) already covers it; if yes, close this card as a duplicate with a note on ^zs51pw4. #hig #strings