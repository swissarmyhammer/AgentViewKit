---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9ba7nccs1p9w82cdygg2jt5
  text: '2026-12-08: the coordinator put a HOLD after the merge (07e1e9dc): the user is asked again, because Esc COMMITS a field in EditorKit (it does not revert), so without Revert Field no way puts back the first value. 07e1e9dc is test-only (3 hosted tests, their helper, 1 doc sentence); the command is EditorKit''s and still exists. If the user keeps Revert Field: revert 07e1e9dc. EditorKit asked to hold ^gk63zrs.'
  timestamp: 2026-12-08T17:11:47.340724+00:00
position_column: done
position_ordinal: ffffffffff8a80
title: 'Revert Field goes: remove each use of editor.revertField'
---
User decision 2026-12-08 (through the coordinator): "get rid of revert a field". No reference Mac app has it; Esc already reverts and leaves, and Command-Z undoes. No alias, no replacement. EditorKit removes the command after the last kit says "no call left".

Uses in AgentViewKit (5 files; the kit registers no Revert Field itself, EditorKit's single-line field does):
- Sources/AgentViewKit/Input/AgentOneLineField.swift:13-14: doc text names Revert Field (⌃⌘Z). Remove the sentence.
- IntegrationTests/.../Helpers/SingleLineFieldChecks.swift: typeAndRevertField, revertFieldScope (EditorRevertFieldCommand), expectRevertFieldEmptied, and the doc at :20. Remove them.
- Hosted tests to remove: PermissionCommentFieldHostedTests.revertFieldInTheCommentFieldTakesBackTheTypingAndKeepsTheR... (:185-), ElicitationTextFieldEditingHostedTests.revertFieldInTheFieldTakesBackTheTypingAndKeepsTheReques... (:125-), SessionListSearchFieldHostedTests.revertFieldInTheSearchFieldTakesBackTheTypingAndShowsEachRow (:140-), and the Revert Field sentences in their file docs.
Then: build IntegrationTests (compile), unit suite, review, push; tell editorkit-29 "no call left" for revertField. LOW DISK: run in a worktree that a merged lane frees. #cleanup