---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m98smfdt941x9fscngf37dq6
  text: |-
    Review of de376f53 (read-only review agent, 2026-12-07). The gate is correct (late waiter, several waiters, one resume, isolation). Findings:
    - [x] 1 (important) a production defect (Send never calls the host) made `arrival(of:)` hang in place of a failure. Corrected: `HostRecord.arrival(of:or:)` ends at the first of two events, the arrival or the end of the run (`AgentCommandTarget.finishHostSubmission()` for a Send with text, `finishSend()` for the composer); `registryFixture(heldSendTo:)` stops the test with `#require`. Mutation (Send with text goes to no host): 3 tests fail in 1.3 s, none hangs.
    - [x] 2 (important) the same 30 s flake at line 268 (`aComposerSubmitWhileTheHostRunsDoesNotCallTheHost`). Corrected: the wait ends at the end of the second submit or at a second prompt of the host, with no clock.
    - [x] 3 (nit) the doc of HostRecord names the gate.
    No finding is open.
  timestamp: 2026-12-07T17:43:12.570166+00:00
position_column: done
position_ordinal: ffffffffff8680
title: sendMessageIsNotAvailableWhileTheHostRuns fails at the 30 s time limit of ObservationWait under load
---
Run of 2026-12-07 on the second computer (load about 86, ten sessions), branch status-line-folderwatch (now main 81676570): `ThreadComposerCommandTests.sendMessageIsNotAvailableWhileTheHostRuns` (Tests/AgentViewKitTests/Thread/ThreadComposerCommandTests.swift:342) failed after 48.2 s with "the condition holds, but no observed change came before the time limit of 30.0 seconds passed, or the task was cancelled: the condition must read only observable values". The other 2473 tests passed. The test does not touch the status line. Not run again (rule of the user: no repeat runs).

EditorKit of that build: b31e6fba ("wip"), which contains 18ed7650 ("wip"). 18ed7650 changed `ObservationWait.untilOutcome`: before it, a wait that passed its limit read the condition again and passed when the condition held; now the wait fails when the gate of `BoundedWait.next` closes at the deadline, and the message says "the condition must read only observable values" whenever the condition holds at the time of the message.

Cause, from the code (to confirm): the condition `host.texts.count == 1` reads `HostRecord.texts`, a stored `var` of a `@MainActor @Observable` class (Tests/AgentViewKitTests/Thread/ThreadComposerTests.swift:26-28), changed by `take(_:)` on the main actor. So the read is observable. The message is true also when the change comes AFTER the deadline and before the message reads the condition: the test took 48 s, so the send ran late under load. Thus two corrections: (1) make the test independent of the wall clock: the held host closure records its arrival on a gate that the test awaits (no limit), and then the test checks the availability; (2) for EditorKit: the message of 18ed7650 names one cause, but a late change gives the same text; the message can tell "the condition holds now; it became true after the limit, or it reads a value that is not observable".

Also: audit each other `ObservationWait.until` of the kit (195 calls, 88 files) for a condition that reads a value that is not observable; each one fails with this EditorKit. #bug