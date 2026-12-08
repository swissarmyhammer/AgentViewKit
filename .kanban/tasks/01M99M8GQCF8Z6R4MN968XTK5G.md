---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9antxqavddpz2x0nekg3tmx
  text: 'Decision of the coordinator 2026-12-08: a menu click (and the palette) runs Jump to Session and Expand or Collapse All also while the composer has the focus; only the KEY keeps its text meaning. Needs EditorKit to tell a key from a menu click (the coordinator asks EditorKit). Then change TextInputFocus.gate to gate only the key path, and change the unit test that pins the greyed-out menus.'
  timestamp: 2026-12-08T11:15:18.378881+00:00
- actor: claude-code
  id: 01m9aq2rqj6sx41p68b9mc3eyf
  text: 'EditorKit card ^9tnhdag (2026-12-08): a menu click runs a command while a text field has the focus; only the key keeps its text meaning. Start here when its commit comes.'
  timestamp: 2026-12-08T11:37:03.986289+00:00
- actor: claude-code
  id: 01m9asmrr7hemttz28pjysf2f7
  text: 'EditorKit design (^9tnhdag, commit to come): CommandDefinition gains `keysYieldToTextInput: Bool` (default false). While an editable text view has the focus, the key router gives each key of such a command to the text view first; availability does not change, so a menu click or a palette pick runs it. Work here: remove TextInputFocus.gate from the availability of AgentKeymap.textInputVerbs (Jump to Session, Expand or Collapse All), set keysYieldToTextInput: true on their definitions, change the unit test that pins the greyed-out menus, and add a test that the key still goes to the composer.'
  timestamp: 2026-12-08T12:21:50.983513+00:00
position_column: done
position_ordinal: ffffffffff8b80
title: Jump to Session and Expand or Collapse All are off in the menus while the composer has the focus
---
From lane A (fe66a622, rebased 45b8fd50, 2026-12-07): each new standard key of the kit is unavailable while a text input inside its scope has the focus, so that a key keeps its text meaning in a text field (TextInputFocus.gate). The composer is inside the thread scope, and the registry cannot tell a key from a menu click, so Jump to Session (⇧⌘O) and Expand or Collapse All (⌥⌘→) are greyed out in the menus and the command palette while the user types in the composer (a unit test pins this today). Question for the user or the coordinator: ⇧⌘O and ⌥⌘→ have no text meaning in the composer (an EditorKit text view; check its CUA keymap), so they could stay available there. Options: (1) gate only the keys that the focused text input binds (read EditorKit's keymap of the text input); (2) keep the menu item available and gate only the key binding; (3) keep as is. #feature