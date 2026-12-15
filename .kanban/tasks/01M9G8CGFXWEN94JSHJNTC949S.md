---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9gk1m1pe7ycrgkpyf4x40pb
  text: 'EditorKit main 26d9c7c9 has ^84m4ms5: with `.editorTakesScopeFocus(false)`, Cancel Edit in a bare in-place EditorView drills out from the editor''s own path. Its hosted test is EditorFocusedPathMenuHostedTests ("Esc in a bare in-place editor that takes no scope focus leaves to the card; Esc again cancels the card"). The test `escapeAfterACancelEditInAMultiLineFieldRunsCancelRequest` can be enabled on that pin. ^6dzwgfs (command buttons follow availability) is still to come. Do the card when both are in, or enable the test now and keep the re-mount until 6dzwgfs.'
  timestamp: 2026-12-10T18:21:58.710944+00:00
- actor: claude-code
  id: 01m9gv7qtjr6nyrsffkz1bqe8v
  text: |-
    EditorKit ^6dzwgfs is on main at b88c660a: a command button follows its command's availability with no re-mount. There are two forms:
    1. Preferred: availability that reads @Observable state redraws by itself. Move ElicitationView's `@State values` into an @Observable model that the mount's closures read, then delete `.onChange(of: blocks.canSubmit()) { attach() }` and `.onChange(of: blocks.canDecline()) { attach() }`.
    2. Fallback: replace those re-mounts with `.onChange(of: blocks.canSubmit()) { system?.availabilityChanged(at: path) }`, and the same for canDecline.
    Pin EditorKit b88c660a or newer (the tracked Package.resolved, with a run). With ^84m4ms5 (26d9c7c9), this card is now unblocked.
  timestamp: 2026-12-10T20:45:07.794671+00:00
- actor: claude-code
  id: 01m9vt792pbwrz0ke7xq6t2k0d
  text: 'Done (be9dda57). The pin c78b87c8 already contains EditorKit 26d9c7c9 (^84m4ms5) and b88c660a (^6dzwgfs), so no pin change. Form 1 (preferred): the answers of ElicitationView moved from `@State values` to `@State answers: ElicitationAnswers` (@Observable); `values` is a computed property over it, so the Send Answer availability closure reads observable state. The three `.onChange(of: blocks.can…()) { attach() }` re-mounts and their comment are deleted from ElicitationCommandsModifier. `escapeAfterACancelEditInAMultiLineFieldRunsCancelRequest` is enabled (the multi-line field already has `.editorTakesScopeFocus(false)`). Tests: typingInTheFieldWritesTheAnswerAndEnablesSubmit and the rest of ElicitationTextFieldEditingHostedTests, ElicitationViewHostedTests, RequestCardKeysHostedTests, RequestCardFieldKeysHostedTests (with the enabled Esc test): 97 hosted tests passed.'
  timestamp: 2026-12-15T02:59:02.870168+00:00
depends_on:
- 01M9H1J7FHX6SGV048KGJKM73W
position_column: done
position_ordinal: ffffffffffc480
title: 'After EditorKit 84m4ms5 and 6dzwgfs: remove the request card''s re-mount workaround, and enable the Esc-after-Cancel-Edit test'
---
From ^jsjt7y8. Two EditorKit changes that editorkit-29 took on 2026-12-10:
- ^6dzwgfs: `EditorButton(command:)`, and the menu, context-menu and palette rows, follow the availability of their command through Observation. When it is pinned, remove the workaround in Sources/AgentViewKit/Elicitation/ElicitationCommands.swift that re-mounts the card's commands on each change of availability. Its comment names this. The test `typingInTheFieldWritesTheAnswerAndEnablesSubmit` must still pass.
- ^84m4ms5: with `.editorTakesScopeFocus(false)`, Cancel Edit drills out from the editor's own path, so it stops at the card. When it is pinned, enable `escapeAfterACancelEditInAMultiLineFieldRunsCancelRequest`.
Pin both EditorKit ids. #elicitation #editorkit