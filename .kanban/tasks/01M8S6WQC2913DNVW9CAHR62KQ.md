---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8s7337gyxv342s8pmsnynm7
  text: 'Research: the submit path of Send Message in a read-only thread with the composer of the host is AgentCommandTarget.perform(.send) -> send(payload:to:) -> composer?.submit() (AgentComposerHook) -> PromptInputView.submit(). With a submit hook, PromptInputView.submit() starts an unstructured `Task { @MainActor in ... }` and returns at once. That task awaits the hook (ThreadComposerRouting -> AgentCommandTarget.submitToHost), which starts a second main-actor task (startHostSubmission) that runs the host closure. Only when the first task resumes does it call send(result) -> apply(_:text:...) -> takeInput, which clears the text binding, that is the draft (PromptDraft). Thus the clear needs at least three later main-actor turns, and no reference type keeps the first task, so a test has nothing to await. Plan: the composer hook gives its submit run back (`submit` returns `Task<Void, Never>?`), AgentCommandTarget keeps the run that Send started, and `finishComposerSubmit()` awaits it. The fixture gets the target through a side-card probe (as ThreadSlotChainTests.ProbeCard).'
  timestamp: 2026-12-01T16:30:32.176677+00:00
- actor: claude-code
  id: 01m8s802jjyajp3mahd8wg45gz
  text: |-
    Cause: Send Message runs AgentCommandTarget.send(payload:to:) -> AgentComposerHook.submit -> PromptInputView.submit(). With the submit hook of the host composer, submit() started an unstructured `Task { @MainActor in ... }` and kept no handle. That task awaits the hook (ThreadComposerRouting -> AgentCommandTarget.submitToHost), which starts a second main-actor task (startHostSubmission) that runs the host closure. Only when the first task resumes does send(result) -> apply -> takeInput clear the text binding, that is the PromptDraft. Thus the clear comes only after three or more later main-actor turns. The test waited for that clear with `ObservationWait.until` (30 s guard). Under load (a full run plus a Testudo UI run; one main-actor turn took up to 18 s), the guard passed before the turns ran.

    Fix (behavior-neutral): AgentComposerHook.submit (and ComposerCommandProbe.submit) now returns `Task<Void, Never>?`: the run of the submit hook, or nil when the submit ended in the call. PromptInputView.submit() returns that task (`@discardableResult`). AgentCommandTarget keeps the run that Send started (`composerSubmission`), and `finishComposerSubmit()` awaits it. ThreadComposerCommandTests.ThreadFixture gets the target from a side-card probe (ThreadSlotChainTests.ProbeCard) and `finishSend()` awaits `finishComposerSubmit()`. sendMessageGivesTheDraftToTheHostOneTime and sendMessageClearsTheDraftWhenTheHostReturns now await the end of the submit, with no clock. RED (stub finishComposerSubmit that returned at once): both tests failed (`host.texts == [Self.prompt]`, `host.texts.count == 1`). GREEN: 13/13.

    Other tests with the same pattern (an `ObservationWait.until` whose change needs later main-actor turns, so the 30 s guard can pass under load). Not fixed here:
    - ThreadComposerCommandTests: `registryFixture(heldSendTo:)` (waits `!host.texts.isEmpty` after a Send with a text payload: startHostSubmission task); the second-send test (waits `second.result != nil || host.texts.count > 1`); sendMessageIsNotAvailableWhileTheHostRuns (waits `host.texts.count == 1` after Send; the held host never ends, so it needs an awaitable for "the host closure started").
    - Commands that start a request in a main-actor task, then wait for the sender: ThoughtLevelAccessoryTests.aChoiceInTheFieldSendsSetConfigOptionWithThatValue (`!sender.sent.isEmpty`), ConfigOptionCommandsTests.aRunOfAValueCommandSendsSetConfigOptionWithThatOptionAndValue (`!sender.sent.isEmpty`), AgentCommandsTests.dispatchingCancelSendsSessionCancel (`!sender.sent.isEmpty`) and the other AgentCommandsTests waits (transcript counts, pendingPermissions, agentState, promptTexts, targets.values).
    - Scripted-session waits on transcript or state: ScriptedSessionTests, SensitiveElicitationTests, SessionBreadcrumbTests, NestedDemoAgentTests, UnavailableReasonTests (`child.isClosed`), CancelAvailabilityTests, ScriptedChildSessionTests, SessionFocusTests, ThreadAccessibilityTests, TranscriptRowStackResetTests, ForkFromHereCommandTests, ExportMarkdownCommandTests, ConversationShortListTests, ToolCallBackgroundTests, ExpandedBlocksStoreTests, SideQuestionCardTests, TranscriptSearchLookupTests, TranscriptEntryLookupTests, TranscriptRowHeightsTests (transcript counts and heights), NewSessionRequestTests, DemoAgentTests, DemoGalleryTests, DemoAgentMessageIdTests.
    - Layout and scroll waits that need run-loop turns: ConversationFirstLayoutTests, ConversationStartTests, ConversationKeptEdgeTests, ConversationBottomBarTests, ConversationTallBarTests, MovingThread helper (bottomScrolls, visibleIDs), TranscriptRowHeightBed helper (heights).
  timestamp: 2026-12-01T16:46:21.778115+00:00
- actor: claude-code
  id: 01m8s83w6s3jvwakmfaftxgqb8
  text: |-
    ### implement — changed
    - evidence: commit 07ad9df8 on branch worktree-agent-a99966f3a005d4c81. `swift test --filter ThreadComposerCommandTests` 5/5 green (13 tests each). One full `swift test`: 2294 tests in 286 suites passed, plus 58 tests in 12 suites passed. 8 files: Sources/AgentViewKit/Commands/AgentCommandTarget.swift, Sources/AgentViewKit/Commands/AgentCommandScope.swift, Sources/AgentViewKit/Input/PromptInputView.swift, Tests/AgentViewKitTests/Thread/ThreadComposerCommandTests.swift, and the hook closures in AgentCommandsTests, InsertMentionCommandTests, SideCardCommandsTests, UnavailableReasonTests.
    - next: /review
  timestamp: 2026-12-01T16:48:26.329098+00:00
- actor: claude-code
  id: 01m8s8cv13c4705576fc0x6c21
  text: |-
    ### review — clean
    - evidence: review sha 07ad9df8~1..07ad9df8: 0 findings (8 files, 14 validator passes, 0 failed, 0 skipped). ThreadComposerCommandTests 5/5. Full swift test on merged main 0f5ea162 is green: 2303 + 58.
    - next: The task moves to done.
  timestamp: 2026-12-01T16:53:20.035662+00:00
position_column: done
position_ordinal: ffffffffe080
title: sendMessageGivesTheDraftToTheHostOneTime passes its 30-second wait under load
---
## What
On 2026-12-01 a full `swift test` on main 7dbc04c9 had 1 issue: `ThreadComposerCommandTests.sendMessageGivesTheDraftToTheHostOneTime` (`Tests/AgentViewKitTests/Thread/ThreadComposerCommandTests.swift:297`), "the change never came" from `await ObservationWait.until { fixture.draft.text.characters.isEmpty }`. A Testudo UI run loaded the Mac at the same time. Alone, the suite passes 3/3.

This is the same kind of fault as ^rx6m72d: the change comes only after one or more main-actor turns, and under load (Swift Testing runs many main-actor tests at once; one turn took up to 18 s, see `Tests/AgentViewKitTests/Helpers/PendingRunLoopBlocks.swift`) the 30 s guard of the wait passes.

Find which step clears the draft after `performSend()` (the composer submit path), and make the test certain: drive that step directly, or wait on an awaitable that ends exactly when the submit ends (as `finishPendingHeights()` in ^rx6m72d). Search the other tests for the same pattern (an `ObservationWait.until` whose change needs a later main-actor turn) and list them on this card.

## Cause
With the submit hook of the host composer, `PromptInputView.submit()` started an unstructured main-actor task and kept no handle. That task awaits the hook, which starts a second main-actor task for the host closure (`AgentCommandTarget.startHostSubmission`). Only when the first task resumes does `send(result)` clear the draft. Thus the clear needs three or more later main-actor turns, and nothing gave the test an awaitable. The comments list the fix and the other tests with the same pattern.

## Acceptance Criteria
- [x] The cause is named on this card.
- [x] The test waits on no guard that load can pass: no sleep, poll, retry, clock or time limit as the wait.
- [x] `swift test --filter ThreadComposerCommandTests` passes 5/5, and 1 full `swift test` is green.

## Tests
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #test