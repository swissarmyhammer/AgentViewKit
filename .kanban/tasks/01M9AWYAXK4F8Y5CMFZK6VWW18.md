---
assignees:
- claude-code
position_column: todo
position_ordinal: 8a80
title: 'Revert Field goes: remove each use of editor.revertField'
---
User decision 2026-12-08 (through the coordinator): "get rid of revert a field". No reference Mac app has it; Esc already reverts and leaves, and Command-Z undoes. No alias, no replacement. EditorKit removes the command after the last kit says "no call left".

Uses in AgentViewKit (5 files; the kit registers no Revert Field itself, EditorKit's single-line field does):
- Sources/AgentViewKit/Input/AgentOneLineField.swift:13-14: doc text names Revert Field (⌃⌘Z). Remove the sentence.
- IntegrationTests/.../Helpers/SingleLineFieldChecks.swift: typeAndRevertField, revertFieldScope (EditorRevertFieldCommand), expectRevertFieldEmptied, and the doc at :20. Remove them.
- Hosted tests to remove: PermissionCommentFieldHostedTests.revertFieldInTheCommentFieldTakesBackTheTypingAndKeepsTheR... (:185-), ElicitationTextFieldEditingHostedTests.revertFieldInTheFieldTakesBackTheTypingAndKeepsTheReques... (:125-), SessionListSearchFieldHostedTests.revertFieldInTheSearchFieldTakesBackTheTypingAndShowsEachRow (:140-), and the Revert Field sentences in their file docs.
Then: build IntegrationTests (compile), unit suite, review, push; tell editorkit-29 "no call left" for revertField. LOW DISK: run in a worktree that a merged lane frees. #cleanup