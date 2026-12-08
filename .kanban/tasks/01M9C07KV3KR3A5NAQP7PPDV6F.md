---
assignees:
- claude-code
position_column: todo
position_ordinal: '9580'
title: The last direct key handlers become keymap commands (permission, elicitation, row list bridge)
---
User rule (EditorKit ^d6xz3gm): every key except a typed character goes key → keymap → command. Left after 89mwn38: `.onExitCommand` at HumanInTheLoop/PermissionView.swift:196 (cancel the permission), Elicitation/ElicitationURLConsentView.swift:212, Elicitation/ElicitationView.swift:196 (cancel the elicitation); `.keyboardShortcut(.defaultAction)` at Elicitation/ElicitationView.swift:608 (Submit); the AgentRowList `.onKeyPress` bridge (Lists/AgentRowListCommands.swift:391; EditorKit ^d6xz3gm decides whether it offers that bridge). Make each a registered command at its scope with its keymap binding (Esc = cancel via `.cancelCommand`, Return = the default action through Commit/Submit), and remove the direct handler. Tests through the key router. #feature