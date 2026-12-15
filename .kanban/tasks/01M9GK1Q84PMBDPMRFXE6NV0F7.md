---
assignees:
- claude-code
position_column: todo
position_ordinal: 9c80
title: 'Composer Esc: check Leave Composer (agent.leaveComposer) against EditorKit''s new Leave Editor (edit.leave, 59eeb11f)'
---
EditorKit main 59eeb11f adds the command Leave Editor (`edit.leave`), and makes Emacs C-g with nothing to quit run Cancel Edit or the host's Cancel. AgentViewKit de6ac9dc added its own Leave Composer (`agent.leaveComposer`, Esc): it keeps the draft, runs `nav.drillOut`, and otherwise resigns the first responder. Read edit.leave's behavior and availability in EditorKit. If it does the same, bind Esc in the composer to `edit.leave` and remove `agent.leaveComposer` (one command for one behavior). Keep the rules: Esc never stops a turn (D137(i)), and Esc is in every command group. Update the tests and the strings. Also check that C-g in the composer (Emacs) does not reach Stop. #composer #keys