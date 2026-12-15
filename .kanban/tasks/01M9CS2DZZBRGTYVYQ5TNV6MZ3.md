---
assignees:
- claude-code
depends_on:
- 01M98MNFY5PKR5GDBJJCXS2245
position_column: done
position_ordinal: ffffffffffa080
title: 'Remove AgentRowListKeys: the list keys go through .commandKeyRouting()'
---
EditorKit 0faf6896 (^whfxnv8, 2026-12-09) recommends: remove `AgentRowListKeys` and its `.onKeyPress` (Sources/AgentViewKit/Lists/AgentRowListCommands.swift:364-458, the doc at :44). EditorKit's `.commandKeyRouting()` at the window root (TestudoApp applies it) already performs each key at the focused path, with key sequences and the acting window; its text-input rule (`TextInputKeys.hasTextInputFocus`) leaves Return, Esc, arrows and typed characters to a field in edit, the same as our `takesKeys(withFirstResponder:)`. Rule: keys map to commands; only typed characters skip the keymap.
Work: delete the modifier and `firstResponder` reading; each test fixture that drives the list's keys mounts `.commandKeyRouting()` at its root (and hosted tests use the routed `sendKey`, EditorKit 3846c60d); the README/ARCHITECTURE host note already says a host needs the key router. Tests: each AgentRowList key (Open, Delete/Trash, the role keys) works through the router; a field in edit in a row keeps Return/Esc/arrows. Needs the EditorKit pin of ^cxs2245 (3846c60d or later). #refactor #keys