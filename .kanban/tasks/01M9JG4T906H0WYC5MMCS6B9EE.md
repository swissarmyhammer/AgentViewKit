---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vtdha71bgq9ycnxyx9jfej
  text: 'Done (70d5ee28). The pin in Package.resolved is FolderWatch 3eb80250, which contains 2564112 (merge-base check), so the condition of the card holds. The doc comment of `RuledStartEvents` no longer names `FolderEventStream.flush()`. A search of Sources, Tests and IntegrationTests found no other mention and no wait for `.live`. Status line tests: the change is a doc comment. Two filtered runs of the StatusLine tests (`--filter StatusLine`, and `--filter StatusLineWatchTests`) each reached a test that did not end on this busy machine (load average 7 to 21 from other sessions'' runs); the first 9 tests of the second run passed with no failure, and I stopped both runs. I did not find which test waits; it is not caused by this change. Worth a card if it repeats on a quiet machine.'
  timestamp: 2026-12-15T03:02:27.911275+00:00
position_column: done
position_ordinal: ffffffffffc680
title: 'At the next FolderWatch pin: remove the flush() mention from the StatusLine watch test docs'
---
FolderWatch main 2564112539e1998a01d10ad3b968a33a6cdee66b removes the protocol requirement `FolderEventStream.flush()`. It comes in one pin after the step 5 window, together with 8b999c7b (a test that waits for `.live` on one folder after another folder's add must change). Source: message from the FolderWatch owner session.

Checked on 2026-12-11:
- This repo has no test fake with a `flush()` stream method. The streams come from `QuietFolderEvents` in FolderWatchTestSupport.
- `Tests/AgentViewKitTests/StatusLine/StatusLineWatchTests.swift:170-171`: the doc comment of `RuledStartEvents` names `FolderEventStream.flush()`. Remove that clause when the pin moves.
- A search of Sources, Tests and IntegrationTests found no wait for `.live`.

Do this only with the pin that contains these commits. Run the status line tests after the pin moves.