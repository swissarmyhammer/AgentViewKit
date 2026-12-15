---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vrdv199z7yy41v7tynnwdy
  text: 'Cause, from the code: `disconnect()` does finish the stream (SessionModel closes and `finishUpdateTaps()` ends the tap, so the announcement stream ends). The first wait (ObservationWait) cannot throw. The throw was `reader.boundedValue()`: BoundedWait.next races a timer task (`Task.sleep(until:)` then `gate.close()`) against the task that waits for the reader. After a process stall longer than the 30 s bound, both are ready at once and the timer can run first, so the wait reports no end though the reader ended. Fix (TurnAnnouncementFixtures.collect): the reader writes into a WaitableState (texts and isEnded); the wait uses `waitOutcome`, and at the bound the fixture reads `isEnded` once more. An ended stream passes; only a stream that has not ended records the issue and throws BoundedTaskError.noEnd, so a defect still fails and does not hang. A stall cannot be made in a unit test without a 30 s wait, so no new test; the 6 TurnAnnouncementTests pass (commit above).'
  timestamp: 2026-12-15T02:27:40.713139+00:00
position_column: done
position_ordinal: ffffffffffc280
title: 'TurnAnnouncementTests: theFirstIdleAfterTheEchoOfAPromptAnnouncesThatTheResponseIsComplete fails when the whole unit run stalls'
---
## What happened
In the full unit run of ^req2770 (2026-12-10, on the remote Mac), `theFirstIdleAfterTheEchoOfAPromptAnnouncesThatTheResponseIsComplete` failed after 89.5 s at Tests/AgentViewKitTests/Accessibility/TurnAnnouncementTests.swift:51: `TurnAnnouncementFixtures.collect(...)` threw ("<not evaluated>"). In the same run, 191 tests ended after 80-89 s, so the whole run stalled for about 89 s. The suite passed alone right after (6 of 6). The ^req2770 change does not touch this code.

## Cause to find
Sources/AgentViewKitTestSupport/TurnAnnouncementFixtures.swift:45 `collect` waits with `ObservationWait.until(within: BoundedWait.defaultBound)`, then `reader.boundedValue()`. A stall of the process longer than the bound fails the test, though the code is correct. Find which wait threw (the first wait returns with no error, so probably `boundedValue()`), and why the reader did not end: does `disconnect()` always finish the `announcements` stream?

## Do
- [ ] Find the cause from the code (no repeat runs to find a flaky test).
- [ ] Make the test fail only on a real fault: for example end the stream from the disconnect with no time race, or name a source for the bound.
- [ ] A test must fail, not hang.
#test