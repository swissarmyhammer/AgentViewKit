---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9a80
title: New Session is the ⌘N role of the session list (EditorKit StandardRole.newItem)
---
EditorKit 844842ec (^0gv36hq, 2026-12-08): ⌘N is one contextual role, `StandardRole.newItem`. The app's `file.newItem` has ⌘N and the one File > New row, whose title follows the focus. A list whose items a user makes binds: `registry.bind(.newItem, to: <its New command titled with the noun>, policy: .offers, at: listScope)`; the command has NO ⌘N key of its own and NO File menu row; `.offers` lets a command that cannot run fall through to the app default.

AgentViewKit: the session list has only a button "New Session" (Sources/AgentViewKit/Sessions/SessionListView.swift:224, identifier session-list-new). Add a command `agent.newSession` ("New Session", symbol AgentSymbol.newSession) at the session list scope that runs the same closure as the button, with availability (unavailable with a reason when the host gives no new-session action), and bind `.newItem` to it with `.offers`. Tests: at the session list scope the role resolves to New Session; the command has no key and no File menu placement; when it cannot run, the role falls through. Check other lists of the kit where a user makes items (none known). Needs the EditorKit pin at 844842ec or later: after lane B (^s888941). #feature