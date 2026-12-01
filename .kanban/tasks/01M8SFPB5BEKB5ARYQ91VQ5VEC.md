---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sg1emt0s007y5v3z92379d
  text: 'Research: no test pressed the "Open session" button before. The tests of `ToolCallChildLink` in `Tests/AgentViewKitTests/Sessions/SessionBreadcrumbTests.swift` check only the child of the entry and `isFinishedAgentCall`. No IntegrationTests test uses `tool-call-open-session`. Thus the new tests are unit tests with no window: a new suite `ToolCallOpenSessionTests` in the same file mounts `AgentThreadView` in `HostedViewHarness` (a window that is never ordered in, as in `ConversationShortListTests`), expands each row (`ExpandedBlocksStore { _ in true }`) and does the accessibility press of the button. No hosted test waits for a window run.'
  timestamp: 2026-12-01T19:06:55.514358+00:00
- actor: claude-code
  id: 01m8sgdkzshxjr9bgt67dhmys4
  text: |-
    Implementation landed in commit 00df54b5 on branch worktree-agent-a809aecace1721ace. Public API: `AgentThreadView.threadOpenSession(_ action: @escaping @MainActor (SessionId) -> Void) -> Self`. The view keeps the action in a private property and sets `OpenSessionAction(run: hostOpenSession ?? show)`. RED: the build failed with "value of type 'AgentThreadView<EmptyView>' has no member 'threadOpenSession'". A mutation check (fallback set to a no-op in place of `show`) made `withNoActionOfTheHostThePressShowsTheChildInPlace` fail, so the test sees the show in place. No hosted IntegrationTests test was necessary. No test waits for a window run.

    ### implement — changed
    - evidence: commit 00df54b5; 3 files: Sources/AgentViewKit/Thread/AgentThreadView.swift, Sources/AgentViewKit/Items/ToolCallView.swift (doc comment only), Tests/AgentViewKitTests/Sessions/SessionBreadcrumbTests.swift (new suite ToolCallOpenSessionTests, 3 tests); `swift test`: 2306 tests in 287 suites passed, plus 58 tests in 12 suites passed; 0 failures.
    - next: /review
  timestamp: 2026-12-01T19:13:34.201412+00:00
- actor: claude-code
  id: 01m8sgy9g8wc12sdy7rg2y00c0
  text: |-
    ### review — clean
    - evidence: review sha 00df54b5~1..00df54b5. 3 files reviewed. 0 findings (0 confirmed, 1 refuted, 7 attempted, 0 failed). The task has no prior Review Findings sections. All acceptance criteria and test items are checked. Full swift test on main 9cb4476c is green: 2350 + 58.
    - next: The task moves to done.
  timestamp: 2026-12-01T19:22:40.520285+00:00
position_column: done
position_ordinal: ffffffffe580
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
- [x] With `.threadOpenSession { opened.append($0) }`, a press on "Open session" of an `agents` call with a live child appends the child id one time, and the thread still shows the root.
- [x] With no host action, the press shows the child in place (as today).

## Tests
- [x] The two tests above (the brief has the fixtures: `ScriptedSession.announceChild`, `sendAgentToolCall`). RED first. With no window if the existing test of the button has none; if the existing test is hosted, write the new one beside it and compile it (a window run needs a GO from testudoapp-4f).
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #thread