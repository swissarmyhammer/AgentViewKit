---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m98mvyagw7ssycge39w2frc7
  text: |-
    Review of 81676570 (read-only review agent, 2026-12-07). Findings:
    - [ ] 1 (important) StatusLineModel.watch(paths:): a new watch of a path whose proof is already live (proofs stay after a sink goes away; another model on the shared watcher, or a toggle of ignoreSubmodules) gets no `.live` batch, so a change during the read that found the root is lost. Fix: when a new watch is `.live` right after the add, read once.
    - [ ] 2 (important) watchState is computed only at batches and in watch(paths:); a stream change by another receiver of the shared watcher makes the folders notWatched with no batch, so the model shows `.live`. Fix: follow `folderWatcher.stateChanges()` while a watch exists.
    - [ ] 3 (important) readChanges awaits one full read for each batch; batches during a slow read queue up and are read one by one. Fix: one pending flag and one read loop that merges the batches.
    - [ ] 4 (nit) no way for a host to give its FolderWatcher to the views (StatusLineView, StatusBarItems make StatusLineModel()); ARCHITECTURE says watchState "tells the view", but no view reads it. Fix: an environment value `.statusLineFolderWatcher(_:)`; correct the doc.
    - [ ] 5 (nit) watchState(of:) takes the first notWatched in dictionary order, so markerError can switch between nil and a code. Fix: prefer a failure, in a fixed order.
    - [ ] 6 (pre-existing) watchedPaths: `hasPrefix(root + "/.git")` also matches `root/.github`. Fix: `== root/.git || hasPrefix(root/.git/)`.
    No defect found: follow during an await, leaks, read loop, path form, `.failed`, time in tests.
  timestamp: 2026-12-07T16:19:54.320107+00:00
- actor: claude-code
  id: 01m98qgx6h6ff5zvtkzrk0dcc1
  text: 'All six findings are corrected in 5152140b, each with a test in StatusLineWatchTests: [x] 1 aWatchOfAPathThatIsAlreadyLiveReadsAgain, [x] 2 theStateFollowsAStreamChangeThatAnotherReceiverCauses, [x] 3 theChangesDuringASlowReadGiveOneMoreRead, [x] 4 aHostWatcherReplacesTheWatcherOfTheModel (+ ARCHITECTURE), [x] 5 theStateOfTheLineJoinsTheStatesOfTheWatches, [x] 6 aFolderNamedLikeTheGitFolderIsNotTheGitFolder. Unit suite: 2479 + 58 pass (with the local pin set). No finding is open.'
  timestamp: 2026-12-07T17:06:18.449934+00:00
position_column: done
position_ordinal: ffffffffff8580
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