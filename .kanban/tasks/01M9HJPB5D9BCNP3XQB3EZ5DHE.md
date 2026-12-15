---
assignees:
- claude-code
position_column: todo
position_ordinal: a680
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