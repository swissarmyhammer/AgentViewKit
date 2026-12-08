---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m98tv53fafs372fnpawsb0qv
  text: |-
    More data, 2026-12-07 ~12:00, load average about 21:
    - Hosted run (1138 tests): 4 failures in ComposerCompletionRoutesHostedTests (:355, :393, :429, :434), all "the condition holds, but no observed change came before the time limit of 30.0 seconds". These were REAL non-observable reads in callers of RenderedMount.renderAfter (local vars `calls` and `submissions`, an accessibility hint, a Mutex, and PromptEditorSession.pendingMentionTokens, which was not observable). Before 18ed7650 they passed only at the 30 s limit (30-60 s each). Corrected: an @Observable HookRecord in the test, and an @Observable store of the pending tokens (PendingMentionTokens); 16 tests pass in 5 s.
    - Unit run (2479 tests): 2 failures with the same text, both OBSERVABLE reads that came late under load: ConversationStartTests.swift:116 (`thread.bottomScrolls.count > 0`, 93.6 s) and the MovingThread wait of aRowInViewMovesOnlyByTheScrollWhenTheRowsUnderTheBarGetTheirHeights (68.2 s). Both passed in the two earlier full runs today. Not run again (rule). These are the case of the proposal of this card: a late observable change fails with the text of a non-observable read.
  timestamp: 2026-12-07T18:04:19.951776+00:00
- actor: claude-code
  id: 01m99c1q1fs3rgkf00hdybmc22
  text: 'EditorKit (card ^1n50055 / ^0e13kmj, 2026-12-07) sent three options for the USER; not decided, do not implement. Fact: the observation stays registered after the gate closes, so a flag set by onChange can tell a late observed change from a non-observable read. A: a late observed change passes; the limit only ends a hang (~15 lines; some failures become passes; a slow event hides). B: same pass/fail, three true texts: "never came" / "an observed change came, but after the time limit: the run was slow, or the limit is too short" / "the condition reads a value that is not observable" (~10 lines; no outcome changes; load failures stay but are triaged fast). C: the timer on the main actor (order, not wall clock); helps only one hop; not deterministic to test; not recommended. EditorKit recommends B now, then A on top if the user says the limit is only a guard against a hang. AgentViewKit agrees with that order. Callers (approx.): EditorKit 90, AgentViewKit 1572, KanbanViewKit 140, SnapshotViewKit 43, TestudoApp 3017.'
  timestamp: 2026-12-07T23:05:00.719821+00:00
- actor: claude-code
  id: 01m99j0pbrvnz50ygvmmawwbgh
  text: 'DECIDED and built in EditorKit main c77e1cb9 (EditorKit card ^4kyj9qc, 2026-12-07): option A with the three texts of option B. The limit only guards against a change that never comes. Gate closed first: condition holds + an observed change came (also late) = PASS; holds + no observed change = fail "...the condition reads a value that is not observable"; false + a late change = fail "an observed change came, but after ...: the run was slow, or the limit is too short"; false + no change = fail "the change never came". No pass becomes a failure. LEFT FOR AGENTVIEWKIT: move the local EditorKit pin to c77e1cb9 AFTER the running lanes A, C1 and D merge (they build against the current pin), then run the full unit and hosted suites, and close this card.'
  timestamp: 2026-12-08T00:49:18.712077+00:00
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