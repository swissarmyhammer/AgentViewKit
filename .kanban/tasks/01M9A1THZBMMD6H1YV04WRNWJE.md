---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8e80
title: Move the 6 calls of the deprecated sync waitForLiveBeacons to the async form (EditorKit 51991c7c)
---
EditorKit main 51991c7c (card ^e0sbkpt): EditorTestSupport `waitForLiveBeacons(_:in:within:) async -> Bool` waits on the observed `GeometryRegistry.beaconRevision`, with no clock poll; use `try #require(await waitForLiveBeacons(paths, in: system))`. `LayeredControlWindow.init(layout:waitingFor:control:)` and `expectLeafControlWinsTheHitTest(_:layout:sourceLocation:control:)` are `async throws` too. The sync forms are deprecated and EditorKit card ^x45d67y removes them when each kit says "no call left". AgentViewKit has 6 calls in 5 hosted files: Lists/AgentRowListSectionsHostedTests.swift, HumanInTheLoop/PermissionCardFocusLookHostedTests.swift, Helpers/CommandWindow.swift, Commands/AgentItemFocusHostedTests.swift, Thread/EmptyThreadClickFocusHostedTests.swift (IntegrationTests). Do it AFTER lane B (EditorKit navigation keys, branch lane-b-editorkit-keys) merges, with the EditorKit pin moved to 51991c7c; run those hosted suites through the window lock; then tell the coordinator "AgentViewKit has no call left". #test