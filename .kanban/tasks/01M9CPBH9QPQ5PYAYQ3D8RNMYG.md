---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9d731sg3sxteh0hwn7a23ky
  text: 'Also from the review of dd07265 (FolderWatch stream-end backlog fix, 2026-12-09): (1) a start job whose watcher has already ended still waits for both queues and starts a stream it then ends; check `self == nil` before `startStream`. (2) The docs say "at most three streams"; the real figure is two open plus at most one ending: make the text exact. (3) The descriptor bound assumes FSEvents queues its descriptor close on the events queue inside Invalidate/Release (measured on macOS 27.2); OpenDescriptorTests guards it only loosely.'
  timestamp: 2026-12-09T10:55:19.344803+00:00
- actor: claude-code
  id: 01m9d8s24qpph9366szj0mkksj
  text: 'Also (FolderWatch 5afe8a1, NoDefer measurement, 2026-12-09): Measurements/grouping-latency.md says "A single change comes exactly `latency` after it occurs" — not true: with today''s flags the minimum delivery was 2.00 / 2.14 ms (and 2.23 ms in Router''s run). Correct the sentence (FSEvents can deliver before the latency).'
  timestamp: 2026-12-09T11:24:49.175732+00:00
- actor: claude-code
  id: 01m9d8vhdb42y2sv2dpjfbyk19
  text: 'From Router (2026-12-09): its re-run at load 37-42 gave DispatchSource median 0.2 ms / max 4 ms and FolderWatch median 21-32 ms / max 82 ms; the 980 ms tail of 5afe8a1 (load up to 74) had no DispatchSource sample at the same load. Rule for any later latency-tail measurement: run Router''s harness PART A (both watchers in the same run) so the machine and the stream can be told apart; add that line to Measurements/grouping-latency.md.'
  timestamp: 2026-12-09T11:26:10.347797+00:00
- actor: claude-code
  id: 01m9db97pmsgtr26w4epg9mvc5
  text: 'Lane result (5c95476, not merged yet; waits for the descriptor-growth fix): DONE — WaitQueue one pending wake; endStreamWithNoFolder no repeated numbers; "two open plus at most one ending" docs; grouping-latency.md sentence + Router PART A rule. LEFT (need tests first): (1) changeStructure starts markers before keep → start them at keep, and keep must also start them when the start is refused; test: a held start begun by a structure change, count markers during the hold; (2) deinit during a pending start + `self == nil` check before startStream: only a structure-change start can have no owner; test = endOfTheWatcherWithAHeldEnd + a root change. Also from 133cd28: fakes that capture a TestGate in a closure (GivenFolderEvents onStart { hold.blockUntilReleased() }, HeldEndEvents) keep the gate alive; switch them to `hold.entry` so the new end applies.'
  timestamp: 2026-12-09T12:08:36.308988+00:00
position_column: done
position_ordinal: ffffffffffa680
title: 'FolderWatch start queue: review nits of 78791d4'
---
From the review of FolderWatch afd0rnm (78791d4, 2026-12-09), not blocking:
- `WaitQueue`: wakes with no waiter add up in `wakes`; each stale wake costs one more `isOver` check (a `waitForStarts` actor hop). Collapse to one pending wake.
- `changeStructure` line 549 starts markers on the old stream before the new stream is current; a slow start writes one pass that `keep` cancels. Start them at keep.
- `endStreamWithNoFolder` takes a new number on each call while a start is pending and no stream runs (harmless repeated work).
- Tests missing: a deinit of the watcher during a pending start. #nit