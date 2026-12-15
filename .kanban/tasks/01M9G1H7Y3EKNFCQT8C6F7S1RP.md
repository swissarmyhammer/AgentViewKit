---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9g2jgb90hmcmvf1kdyf9pdd
  text: 'The same pin move also changes FolderWatch''s protocol method (coordinator, 2026-12-10). It becomes `startStream(watching:from:groupingLatency:on:delivering:)` with `from: FolderStreamStart` (`.now` or `.after(id)`), and it has no default. Update the test fake `RefusingThenAcceptingEvents` (Tests/AgentViewKitTests/StatusLine/StatusLineWatchTests.swift:166, its `startStream` at :179) to take the new parameter. Only the test changes.'
  timestamp: 2026-12-10T13:34:06.185791+00:00
- actor: claude-code
  id: 01m9ghtftxt0gxcs7zz5k5jf6q
  text: 'FolderWatch (folderwatch-5a), 2026-12-10: main 3421ef5 adds `FolderWatchError.stopped`, and since 9f4e7d9 `startStream(watching:from:groupingLatency:on:delivering:)` with `FolderStreamStart`, plus the new requirement `FolderEventStream.flush()`. The fake `RefusingThenAcceptingEvents` (StatusLineWatchTests.swift:166) needs both. This is URGENT: the root Package.resolved is gitignored and the kit tracks FolderWatch `branch: main`, so a fresh build of AgentViewKit main already resolves 3421ef5 and does not compile until this lands.'
  timestamp: 2026-12-10T18:00:36.445523+00:00
- actor: claude-code
  id: 01m9ghx8z9s65zjqzre9wemqjj
  text: 'Lane fwpin picked up the card. Research (FolderWatch 7239247..3421ef5, read only): the source breaks are (1) `FolderWatchError.stopped` (new case), (2) `FolderEventService.startStream` takes `from start: FolderStreamStart`, (3) `FolderEventStream` requires `flush()`. Other changes are additive (`FolderWatcher.stop()`, `isStopped`, `liveRouteCount`, test-support additions) or values (`defaultGroupingLatency` 22 ms -> 19 ms; AgentViewKit does not use it). In AgentViewKit only StatusLineWatchSign.reason(of:) and the test fake RefusingThenAcceptingEvents use the changed API. The fake forwards to QuietFolderEvents, whose streams already implement flush(), so the fake needs only the new parameter. Plan: `.failed(.stopped)` shows no sign; `reason(of:)` gives `String?`, nil for `.stopped`.'
  timestamp: 2026-12-10T18:02:07.721746+00:00
- actor: claude-code
  id: 01m9gjnmdgjf58as6cmkxpd6cg
  text: 'Implementation landed (lane fwpin). StatusLineWatchSign.reason(of:) gives `String?`: nil for `.stopped`, so sign(for: .failed(.stopped)) is nil (no sign). The new private failedSign(reason:) builds the sign of a failed start. New test aWatcherThatTheAppStoppedHasNoSign; `.failed(.stopped)` is added to the parameterized states of the view test. The fake RefusingThenAcceptingEvents takes `from start: FolderStreamStart` and forwards it to QuietFolderEvents, whose stream implements flush(). RED: the build failed in StatusLineWatchSign.swift (the switch did not cover .stopped); GREEN: the root build with tests passed at FolderWatch 3421ef5. FolderWatch 9bef2c3a changes only doc comments after 3421ef5. Per coordinator: rebased onto main 744eabfa; pins EditorKit 59eeb11f, FolderWatch 9bef2c3a; coordinator note 79: Package.resolved (root + IntegrationTests) is now tracked, .gitignore ignores only ScreenshotTests/ and Examples/** pins; FoundationModelsSkills is aligned to b2f682dc in both files (the root had the older 91fcbca). README build section and ARCHITECTURE status-line paragraph are updated.'
  timestamp: 2026-12-10T18:15:25.872910+00:00
- actor: claude-code
  id: 01m9gmr9j6q1bv5fz1fhayhep5
  text: |-
    ### implement — changed
    - evidence: commits 35745e1a (fix(statusline), 3 files: Sources/AgentViewKit/StatusLine/StatusLineWatchSign.swift, Tests/AgentViewKitTests/StatusLine/StatusLineWatchSignTests.swift, Tests/AgentViewKitTests/StatusLine/StatusLineWatchTests.swift) and 5d6c493d (build: tracked Package.resolved for root + IntegrationTests, .gitignore, README.md, ARCHITECTURE.md), on main 744eabfa. Local builds: root `swift build --build-tests --force-resolved-versions` complete; IntegrationTests same, complete. Remote unit run (`SWIFT_BACKTRACE=... /tmp/sah-build-remote swift test`): exit 0; 2770 tests in 337 suites passed, plus 61 tests in 13 suites passed; aWatcherThatTheAppStoppedHasNoSign passed. No warning in AgentViewKit sources. Open point: mlx-swift is still pinned at 4256565 (note 40 names 6ba624b3), so the run prints the -Wc++17-extensions warnings of the Metal headers; this card did not move that pin.
    - next: review
  timestamp: 2026-12-10T18:51:50.214112+00:00
position_column: done
position_ordinal: ffffffffffaf80
title: 'FolderWatch pin past FolderWatchError.stopped: the status-line watch sign handles a watcher stopped on purpose'
---
From the coordinator (2026-12-10). FolderWatch (owner folderwatch-5a) adds `FolderWatchError.stopped` and a public `FolderWatcher.stop() async`. When the pin of AgentViewKit moves past that commit, Sources/AgentViewKit/StatusLine/StatusLineWatchSign.swift:155 `static func reason(of:)` does not compile: it switches over the error with only `.streamNotStarted` and no default.
Add a `.stopped` arm. A watcher that the app stopped on purpose is not a fault that a person must act on, so show no sign (preferred), or a text in Apple style that says what is true. Add a test for `.stopped`. The other uses (`if case`) do not break.
Do it in the same step as the pin move, not before. #folderwatch