---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9c89xevkvd5sh1d01jrcje4
  text: 'Done 2026-12-09 on EditorKit 3f56cb87: afdd6dc3 + 9fa70483 + 47a79d91. `.secret`: a sensitive elicitation answer (text one-line and multi-line, number, date). `.credential`: an answer whose key names a secret in a non-sensitive request; the terminal inspection "Command" row; the tool call raw input/output rows. A weaker host-supplied model is refused (fail closed). Fail-closed name tests over 15 inspections and all elicitation text fields. One security review; its findings fixed. Unit 2628 + 58, hosted pass. The copied word rule goes with ^s2ygb63.'
  timestamp: 2026-12-09T01:57:18.427112+00:00
position_column: done
position_ordinal: ffffffffff9680
title: Mark the sensitive elicitation answer as a secret (EditorKit secret marking ^1zer2pg)
---
EditorKit ^1zer2pg (2026-12-08) adds ONE secret marking for inspector rows and value fields: secure on screen, no undo entry, no log, no completion or spell check, plus a structural test that fails an unmarked row whose key names token/key/secret/password. The only AgentViewKit secret: the sensitive elicitation answer (`_meta` "sensitive": true; ElicitationSensitivity.swift:5-16, ElicitationFieldContext.isSensitive), ElicitationTextField (ElicitationFieldViews.swift:176; model :232 via OwnModelSlot.makeWithNoUndo; multi-line EditorView :267, one-line SingleLineField :277). Today it is a plain visible field. At the EditorKit pin with the marking: mark both forms; tests that the field is secure, keeps no undo after typing and after Esc (Cancel Edit), and offers no completion. Update the ElicitationSensitivity doc ("keeps a plain text field"). #security