---
assignees:
- claude-code
position_column: todo
position_ordinal: '8180'
title: sendMessageIsNotAvailableWhileTheHostRuns fails at the 30 s time limit of ObservationWait under load
---
Run of 2026-12-07 on the second computer (load about 86, ten sessions), branch status-line-folderwatch: `ThreadComposerCommandTests.sendMessageIsNotAvailableWhileTheHostRuns` (Tests/AgentViewKitTests/Thread/ThreadComposerCommandTests.swift:342) failed after 48.2 s with "the condition holds, but no observed change came before the time limit of 30.0 seconds passed, or the task was cancelled: the condition must read only observable values". The other 2473 tests passed. The test does not touch the status line.

The condition `host.texts.count == 1` reads an `@Observable` value, so the message says that the main actor did not resume the wait before the wall-clock limit of EditorKit `BoundedWait.defaultBound`. Not run again (rule of the user: no repeat runs to find a test that fails sometimes). Make the test deterministic: give the held host closure a gate that the test awaits (arrival), not a wait of an observed change with a wall-clock limit. #bug