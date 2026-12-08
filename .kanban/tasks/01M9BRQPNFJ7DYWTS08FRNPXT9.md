---
assignees:
- claude-code
position_column: todo
position_ordinal: '9380'
title: Mark the sensitive elicitation answer as a secret (EditorKit secret marking ^1zer2pg)
---
EditorKit ^1zer2pg (2026-12-08) adds ONE secret marking for inspector rows and value fields: secure on screen, no undo entry, no log, no completion or spell check, plus a structural test that fails an unmarked row whose key names token/key/secret/password. The only AgentViewKit secret: the sensitive elicitation answer (`_meta` "sensitive": true; ElicitationSensitivity.swift:5-16, ElicitationFieldContext.isSensitive), ElicitationTextField (ElicitationFieldViews.swift:176; model :232 via OwnModelSlot.makeWithNoUndo; multi-line EditorView :267, one-line SingleLineField :277). Today it is a plain visible field. At the EditorKit pin with the marking: mark both forms; tests that the field is secure, keeps no undo after typing and after Esc (Cancel Edit), and offers no completion. Update the ElicitationSensitivity doc ("keeps a plain text field"). #security