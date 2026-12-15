---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vr51bwm5rm9wd52mfajv4d
  text: |-
    Closed as not the same behavior; Leave Composer stays. The card says to bind Esc to `edit.leave` only if it does the same. It does not (EditorKit EditorEditCommands.swift, `leaveEditor`):
    - `edit.leave` does only `drillOut?(.subtree)` and is available only while the editor mount has a drill-out (`isAvailable: $0.drillOut != nil`). Leave Composer (AgentCommandScope.leave) runs `nav.drillOut` at the scope of the composer, and when no scope handles it, the window takes the first responder from the editor (`makeFirstResponder(nil)`). A composer with no enclosing drill-out (a host that places it alone) must still let go of the focus on Esc, so the fallback is required and edit.leave has none.
    - `edit.leave` is a command of the editor's own scope, bound to C-g in Emacs after Cancel Edit. The composer binds Esc at the composer scope with `when: !isInNestedControl`, and keeps Esc in every command group (D137 (d)); that rule has no counterpart in edit.leave.
    Checked: C-g in the composer does not reach Stop. Stop has one chord, `StandardChords.stop` (Command-Period), registered at the composer scope; the composer binds no Emacs key to it, and EditorKit's C-g runs Keyboard Quit, Cancel Edit, Leave Editor. Esc never stops a turn: Esc is bound only to Leave Composer (D137 (i)).
    No code change.
  timestamp: 2026-12-15T02:22:52.284050+00:00
position_column: done
position_ordinal: ffffffffffbe80
title: 'Composer Esc: check Leave Composer (agent.leaveComposer) against EditorKit''s new Leave Editor (edit.leave, 59eeb11f)'
---
EditorKit main 59eeb11f adds the command Leave Editor (`edit.leave`), and makes Emacs C-g with nothing to quit run Cancel Edit or the host's Cancel. AgentViewKit de6ac9dc added its own Leave Composer (`agent.leaveComposer`, Esc): it keeps the draft, runs `nav.drillOut`, and otherwise resigns the first responder. Read edit.leave's behavior and availability in EditorKit. If it does the same, bind Esc in the composer to `edit.leave` and remove `agent.leaveComposer` (one command for one behavior). Keep the rules: Esc never stops a turn (D137(i)), and Esc is in every command group. Update the tests and the strings. Also check that C-g in the composer (Emacs) does not reach Stop. #composer #keys