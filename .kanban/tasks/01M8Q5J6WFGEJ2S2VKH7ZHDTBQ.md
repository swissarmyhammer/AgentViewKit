---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8q600zadc6byhzj4eb0bder
  text: |-
    Cause (found with a temporary print, removed): at `onChange(of: hiddenEntries)` the manager was already pinned and its rows in view were 114/116/118. With exact cached heights, the content becomes shorter in the first layout of the new set, the scroll view clamps the offset to the end, and the visibility report of the clamp runs before the change action. `keepShownRowInView` then returned at its pin guard. Without a cache, the content did not shrink in that layout, so the test passed.

    Fix: `HiddenEntriesAnchor` (Sources/AgentViewKit/Thread/HiddenEntriesAnchor.swift), a non-observable record in `@State` of ConversationView. `noteVisible` gives it each report before the manager takes it; the first report of a new set keeps the first shown row in view and the pin state from before. `keepShownRowInView` takes that row. Note: `ScrollAnchorManager.noteJump(to:)` does not clear `isPinnedToBottom`; the next report away from the bottom unpins.

    ### implement — changed
    - evidence: commit 12f0e2e5 — Sources/AgentViewKit/Thread/HiddenEntriesAnchor.swift (new), Sources/AgentViewKit/Thread/ConversationView.swift, Tests/AgentViewKitTests/Thread/HiddenTranscriptEntriesTests.swift (new host-store variant; both variants share one helper). RED: aChangeOfTheHiddenSetKeepsTheFirstShownRowInView failed (rows 108...118 in view, key row 58), also with a host store. GREEN: HiddenTranscriptEntriesTests 13/13.
    - test: green — `swift test`: 2266 Swift Testing tests in 280 suites passed; 58 tests in 12 suites passed; XCTest 0 tests; no warnings of the changed files.
    - next: /review.
  timestamp: 2026-11-30T21:32:54.122918+00:00
- actor: claude-code
  id: 01m8q6cxaf06cq1spsp9x4c6w7
  text: |-
    ### review — findings
    - evidence: review sha 12f0e2e5~1..12f0e2e5 — 1 finding (1 confirmed, 0 refuted) — Sources/AgentViewKit/Thread/HiddenEntriesAnchor.swift:33
    - next: Replace the keptRow and hasKeptRow pair with one enum of the three states, then review again.
  timestamp: 2026-11-30T21:39:56.367112+00:00
- actor: claude-code
  id: 01m8q6xjhemdtep07bke70wzdv
  text: |-
    ### implement — changed
    - evidence: commit 3ff6ee81. The state-modeling finding is corrected: `HiddenEntriesAnchor` keeps `private enum KeptReport { case none; case reported(row: String?) }` in place of `keptRow: String?` plus `hasKeptRow: Bool`. `noteReport` sets `.reported(row:)` one time; `takeKeptRow` switches on the enum. The other optional of the file (`hidden: Set?`, nil before the first report) is a true absence.
    - test: green — `swift test`: 2273 tests in 281 suites passed; 58 in 12 passed. HiddenTranscriptEntriesTests are in that run. A first full run had 4 flaky mouse-move issues in other suites, with no relation to this file (see ^5qqab3j).
    - next: /review.
  timestamp: 2026-11-30T21:49:02.382511+00:00
- actor: claude-code
  id: 01m8q74tethmyz5bh965x0vm37
  text: |-
    ### review — clean
    - evidence: review sha 3ff6ee81~1..3ff6ee81 — 0 findings, 0 confirmed, 1 refuted; 7 files reviewed, ARCHITECTURE.md not reviewed (no validator). All prior findings are ticked.
    - next: none. The task is in done.
  timestamp: 2026-11-30T21:52:59.866548+00:00
position_column: done
position_ordinal: ffffffffd580
title: A change of the hidden entry kinds loses the first shown row in a thread with a height cache
---
## What

`HiddenTranscriptEntriesTests.aChangeOfTheHiddenSetKeepsTheFirstShownRowInView` passed only because its `MovingThread` had no height cache (no store of the expanded blocks). With a cache, the test fails. The list goes to the bottom (rows 108...118 in view) and does not keep the first shown row (row 58) in view.

The failure is the same with a store from the host (`MovingThread(session:frames:expandedBlocks: ExpandedBlocksStore())`), so the default store of ^5qqab3j does not cause it. Each `AgentThreadView` has a cache, so the real app has this defect: a change of the hidden kinds (TestudoApp chat filters) moves the thread to the bottom.

The default store of ^5qqab3j gives each bare `ConversationView` a cache, so the test now fails on the main package.

Start points: `ConversationView.keepShownRowInView()` (`showItem` -> `scroll(to: .item)`), `TranscriptRowStack.apply(_:)` (a change of the hidden kinds moves no offset), the scroll of the stack to an item whose row is not mounted.

## Acceptance Criteria

- [x] With a height cache, a change of the hidden kinds keeps the first shown row in view.
- [x] `HiddenTranscriptEntriesTests.aChangeOfTheHiddenSetKeepsTheFirstShownRowInView` passes with the default store and with a host store.

## Tests

- [x] Add a test of the same scenario with a host store (`aChangeOfTheHiddenSetWithAHostStoreKeepsTheFirstShownRowInView`).
- Headless. No sleep, poll, retry, clock or timeLimit. No window shows.

## Workflow

- TDD. Run only headless `swift test` of the main package.
#scroll-perf #chat-filters

## Review Findings (2026-11-30 15:38)

> Scope: `review sha 12f0e2e5~1..12f0e2e5` — reviewed the diffs only — lines this change added or modified. 3 file(s) reviewed, 0 not reviewed.

- [x] `Sources/AgentViewKit/Thread/HiddenEntriesAnchor.swift:33` `swift/state-modeling` — The pair of `keptRow: String?` (line 30) and `hasKeptRow: Bool` (line 33) lets the type hold states it never means. The three real states are: no report for the set yet, a report with no row in view, and a report with a row. Two fields encode these, so `keptRow` can be set while `hasKeptRow` is false. Each reader must also know that the Bool, not the optional, decides whether a report came first. Replace the two fields with one enum that holds the three states, for example `private enum KeptReport { case none; case reported(row: String?) }`. Then `noteReport` assigns `.reported(row:)` once, and `takeKeptRow` switches on the enum. The impossible combination can no longer be written.
