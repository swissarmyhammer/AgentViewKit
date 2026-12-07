---
assignees:
- claude-code
position_column: review
position_ordinal: '80'
title: 'Status line watcher: lost changes at the stream start, and no test drives the watcher'
---
Audit of `StatusLineFolderWatcher` (`Sources/AgentViewKit/StatusLine/StatusLineModel.swift`), HEAD e2dc9f42, for the coordinator.

WHAT IT WATCHES. `StatusLineModel.watchedPaths` (line 146): the working folder; and `<root>/.git` when the folder is below the repository root. One FSEvents stream, `kFSEventStreamCreateFlagFileEvents`, `kFSEventStreamEventIdSinceNow`, main queue. Each event calls `refresh()` (a full read).

DEFECTS.
- (a) The model starts the stream only after the first read is complete (line 137). A change between the read and the stream start is lost with no signal.
- No test drives the watcher. All `StatusLineModelTests` use `watchesFolder: false` and call `refresh()`. There is no seam for events.

OTHER GAPS.
- (b) An FSEvents stream gives no event for some seconds after its start (measurement in FoundationModelsKanban).
- (c) A new stream when the watched paths change (after the first read finds the root) has the same start gap.
- (d) If `FSEventStreamCreate` fails, there is only a log entry; the view gets no signal.
- The callback reads no flags (MustScanSubDirs, UserDropped, KernelDropped, RootChanged) and does not set `WatchRoot`. A rename or delete of the root is not seen.

EFFECT. Stale branch name, ahead/behind, counts and file list until the next event, the end of a turn (`StatusLineFolderFollow`), or a new folder. No timer, so the time has no upper limit when the agent is idle.

JOIN TIME. `latency = 0.5` s. Source: card AVK-10 (01M7JXKZRGBS0269DV9CKWFJ4Q), from TestudoApp D194 (j). D194 not read.

FIX. Move to the shared `FolderWatch` package (`/Users/wballard/github/swissarmyhammer/FolderWatch`, coordinator decision 2026-12-07): one full read at the `.live` batch of each root. #bug