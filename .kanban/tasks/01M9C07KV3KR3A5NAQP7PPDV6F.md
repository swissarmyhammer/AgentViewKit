---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9c7jejv8c9sc9k0e6jjqq6h
  text: 'EditorKit main 54c72938 (^d6xz3gm, 2026-12-08): every non-character key of an EditorKit field/editor goes key → keymap → a command id (edit.move.*, edit.extend.*, edit.delete.*, edit.cursor.*, edit.insertTab, edit.field.next/previous, edit.completion.*, edit.hover.dismiss). While an editor has the focus its scope claims ⌘arrows, ⌘D, ⇧⌘L, ⌥⌘↑/↓, ⌥⇧⌘L: an outer binding of those does not run during an edit. AgentViewKit binds none of those for use during an edit (prompt jumps ⌥↑/⌥↓; Expand All ⌥⇧⌘→; ⌘↓ Open only at list scopes). Nothing removed that AgentViewKit uses. The AgentRowList .onKeyPress bridge waits for EditorKit card ^whfxnv8.'
  timestamp: 2026-12-09T01:44:29.531341+00:00
position_column: done
position_ordinal: ffffffffff9c80
title: The last direct key handlers become keymap commands (permission, elicitation, row list bridge)
---
User rule (EditorKit ^d6xz3gm): every key except a typed character goes key → keymap → command. Left after 89mwn38: `.onExitCommand` at HumanInTheLoop/PermissionView.swift:196 (cancel the permission), Elicitation/ElicitationURLConsentView.swift:212, Elicitation/ElicitationView.swift:196 (cancel the elicitation); `.keyboardShortcut(.defaultAction)` at Elicitation/ElicitationView.swift:608 (Submit); the AgentRowList `.onKeyPress` bridge (Lists/AgentRowListCommands.swift:391; EditorKit ^d6xz3gm decides whether it offers that bridge). Make each a registered command at its scope with its keymap binding (Esc = cancel via `.cancelCommand`, Return = the default action through Commit/Submit), and remove the direct handler. Tests through the key router. #feature