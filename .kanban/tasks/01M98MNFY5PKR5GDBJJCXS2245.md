---
assignees:
- claude-code
position_column: todo
position_ordinal: '8380'
title: 'EditorKit ObservationWait: a change after the limit fails with the text of a non-observable read'
---
For the EditorKit session (none now) and the user. Do not touch the EditorKit checkout: it has uncommitted work that nobody may touch (coordinator, 2026-12-07).

FACT. EditorKit 18ed7650 ("wip", in b31e6fba) changed `ObservationWait.untilOutcome`: at the deadline, `BoundedWait.next` closes its gate and the wait fails. Before, the wait read the condition again and passed if it held. The failure text says "the condition holds, but no observed change came before the time limit ...: the condition must read only observable values" whenever the condition holds when the text is made. That text is ALSO true when an observable change came AFTER the limit: AgentViewKit `ThreadComposerCommandTests.sendMessageIsNotAvailableWhileTheHostRuns` failed so after 48.2 s for a 30 s limit under load, with an observable read (`HostRecord.texts`, an `@Observable` stored var). AgentViewKit corrected that test with a gate (de376f53).

PROPOSAL. At the deadline, keep the observation of the condition registered. If the condition holds: pass when an observed change came after the deadline (a late change); fail with "the condition reads a value that is not observable" only when no observed change came. Then the text tells the two cases apart, and an observable wait does not depend on the load of the run.

QUESTION for the EditorKit session and the user, stated plainly: a wait that passes on a change that came after its limit has, in effect, no limit for a slow run. What is the limit then for? The reading of the coordinator: it only ends a wait whose change never comes. If that is the purpose, the limit is a guard against a hang, the text must say which of the two cases occurred (the change never came; or the condition holds with no observed change, that is a non-observable read), and the late change is a pass.

AGENTVIEWKIT DATA (audit of 189 calls in 87 files, 2026-12-07):
- One clear non-observable read, corrected here: IntegrationTests/.../Style/StatusBarReduceMotionHostedTests.swift:47 waited for `layer.sublayers` of a CALayer; now it renders, runs the pending blocks, renders, and checks the layers as a fact.
- Five mixed reads (a non-observable value, but an observable read in the same condition or a value that does not change after its first read wakes the wait): ThreadComposerHostedTests.swift:115 and :140, ComposerDraftHostedTests.swift:187 and ComposerHarness.swift:101 (`PromptDraftStore` is not `@Observable`; `PromptEditorSession.storedModel` is not observable), ThreadFloatingControlsHostedTests.swift:249 (`ObservationFlag.isRaised` behind a Mutex, raised by the observed `anchors.isPinnedToBottom`), TranscriptRowHeightBed.swift:306 (`NSHostingView.fittingSize`, woken by the observable `FrameChangeCount`).
- Open: the callers of `RenderedMount.renderAfter` (IntegrationTests/.../Helpers/RenderedMount.swift:33) were not each audited; they pass their own condition. #bug #blocked-on-editorkit #editorkit #test