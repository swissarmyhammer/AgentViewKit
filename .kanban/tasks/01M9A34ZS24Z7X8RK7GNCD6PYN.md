---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8880
title: A command scope around the conversation list makes rows in the step that shows them
---
Found in lane B (branch lane-b-editorkit-keys, 2026-12-08). TranscriptFlickWorkTests.aSteadyFlickMountsNoRowInTheStepThatShowsIt passes only because MovingThread mounts ConversationView with NO command scope around it. With the agent command scope of the session around the list (MovingThread isInCommandScope: true, as every AgentThreadView has), the test fails with madeInView.count == 6, with or without the new transcript scope of lane B. So in production the look-ahead mount of the virtual stack does not hold. Probe: set CommandScopeHost isScoped: true in Tests/AgentViewKitTests/Helpers/MovingThread.swift and run TranscriptFlickWorkTests. Find which part of EditorKit's CommandScopeModifier (beacon, coordinate space, preferences, accessibility container, environment transform) delays the mount, and make the flick tests run inside a command scope. #bug