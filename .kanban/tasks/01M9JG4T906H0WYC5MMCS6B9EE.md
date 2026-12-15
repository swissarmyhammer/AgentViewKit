---
assignees:
- claude-code
position_column: todo
position_ordinal: ae80
title: 'At the next FolderWatch pin: remove the flush() mention from the StatusLine watch test docs'
---
FolderWatch main 2564112539e1998a01d10ad3b968a33a6cdee66b removes the protocol requirement `FolderEventStream.flush()`. It comes in one pin after the step 5 window, together with 8b999c7b (a test that waits for `.live` on one folder after another folder's add must change). Source: message from the FolderWatch owner session.

Checked on 2026-12-11:
- This repo has no test fake with a `flush()` stream method. The streams come from `QuietFolderEvents` in FolderWatchTestSupport.
- `Tests/AgentViewKitTests/StatusLine/StatusLineWatchTests.swift:170-171`: the doc comment of `RuledStartEvents` names `FolderEventStream.flush()`. Remove that clause when the pin moves.
- A search of Sources, Tests and IntegrationTests found no wait for `.live`.

Do this only with the pin that contains these commits. Run the status line tests after the pin moves.