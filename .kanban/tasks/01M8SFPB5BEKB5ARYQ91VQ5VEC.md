---
assignees:
- claude-code
position_column: doing
position_ordinal: '8380'
title: 'A host hook for the Open session button of an agents tool call: .threadOpenSession(_:)'
---
## What
Testudo D229 (user: "a subagent is a tool. so drilling from the tool call to open the tab makes the most sense"). Brief: `/Users/wballard/github/swissarmyhammer/.briefs/subagent-drill/agentviewkit-open-session-host-hook.md`.

The "Open session" button of an `agents` tool call card (`ToolCallChildLink` in `Sources/AgentViewKit/Items/ToolCallView.swift`) reads the internal `@Environment(\.openSession)`. `AgentThreadView` (`Sources/AgentViewKit/Thread/AgentThreadView.swift`) sets it to `OpenSessionAction(run: show)`, which shows the child in place. A host cannot set the action.

Add a public host modifier on `AgentThreadView`, in the form of the other host modifiers (`.threadUnavailable(_:)`, `.threadHostHeader(...)`):

```swift
/// The host opens a child session of the tree, for example in its own tab.
/// With no action, the thread shows the child in place.
public func threadOpenSession(_ action: @escaping @MainActor (SessionId) -> Void) -> Self
```

`AgentThreadView` gives the rows the host action when the host set one, else `show(_:)`. The button, its identifier (`tool-call-open-session-<rowKey>`), its hint and the "Finished" label do not change.

## Acceptance Criteria
- [ ] With `.threadOpenSession { opened.append($0) }`, a press on "Open session" of an `agents` call with a live child appends the child id one time, and the thread still shows the root.
- [ ] With no host action, the press shows the child in place (as today).

## Tests
- [ ] The two tests above (the brief has the fixtures: `ScriptedSession.announceChild`, `sendAgentToolCall`). RED first. With no window if the existing test of the button has none; if the existing test is hosted, write the new one beside it and compile it (a window run needs a GO from testudoapp-4f).
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #thread