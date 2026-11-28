---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8gq4z3y7m1g7e0xd9ym5mce
  text: |-
    Research (2026-11-28):
    - Cause: `transcriptRowsHaveDefaultLook` does not read `messageFooter`, `TranscriptRowContent` has no footer data, and `TranscriptRowChrome.message` has no footer node. Thus the cache gives each message row the height with no footer (48 pt), and the real row with `MessageActions` is 73 pt.
    - The footer slot is a closure (`ItemViewRenderer<MessageEntry>`). Each production host (demo `SessionThreadColumn`, the hosted replicas, the gallery, the scroll profile harness) sets `.messageFooter { entry in MessageActions(entry: entry) }`, so the generic modifier sees `Content == MessageActions` at compile time. Plan: the slot keeps a footer kind (`messageActions` or `custom`). The kind goes into the row content: a custom footer makes the message row uncovered (no exact height, so no jump); `MessageActions` adds a chrome node of a probed height (`TranscriptRowMetrics.Atom.messageActions`).
    - Flat form: the footer is a chrome line `.messageActions(look)`. The look (the buttons and their enabled state) comes from the same rules as `MessageActions` (scope availability, or the reasons with no scope), computed in the leaf view of the flat row, so only that leaf observes the session.
    - Harness: spike-final ScrollProfileHarness V0 = recorded session 01M4PF8QH2HSSYSSJS6JVAW9B2 + 50 synthetic turns, `.messageFooter { MessageActions }`, `ExpandedBlocksStore()`.
  timestamp: 2026-11-28T09:18:00.830389+00:00
- actor: claude-code
  id: 01m8grbchks0adjm68zg5srzxr
  text: |-
    ### implement — changed
    - evidence: commit fddd024e (25 files). Decision: a footer kind in the slot (`MessageFooter`: `.messageFooter { MessageActions(entry:) }` is `messageActions`, each other footer is `custom`). Rule adds a chrome node `.messageActions` (probed height); custom footer = uncovered message row (no exact height, no jump). Flat form: chrome line `.messageActions(look)`, look from `MessageActions.Context` in leaf `TranscriptMessageActionsLine`.
    - RED: cached 209 vs mounted 234 (and 177 vs 202): 25 pt. GREEN: parity 0 pt (exactTolerance) for userMessage/agentProse/agentFenced at 320/480/720 and after a resize from 600; flat height == real height. Pixels flat vs real (mean, large part): user 0.065/0.0004 light, 0.071/0.0005 dark; prose 0.121/0.0009, 0.133/0.0011; fenced 0.126/0.0010, 0.133/0.0010 — within RowPixels limits.
    - Flick (50 turns, MessageActions footer): real-row bodies 0. In a scope, the look agrees with the registry (mutation run with no item payload fails the test).
    - Harness transcript (01M4PF8QH2HSSYSSJS6JVAW9B2 + 50 synthetic turns): 312 rows, 103 message rows with a footer. Before: 124 rows kept the old static form (103 messages + 21 terminals). After: 23 (21 terminals: no chrome line; 1 user message with tab-indented lines = indented code; 1 agent message with `<`) — the two messages are Markdown with no picture (`StaticMarkdownPicture.draws`).
    - Tests: root `swift test` 2107 tests / 262 suites + 59 / 12 suites, 0 issues, no warning of the kit. New tests 5 runs alone: 15 tests, 5/5 green.
    - Also removed a `try` with no throwing call in TranscriptFlatRowTests (a warning).
    - Tool friction: each kanban write returns the whole board plan (~190 KB), so the result overflows to a file.
    - next: /review
  timestamp: 2026-11-28T09:38:59.763723+00:00
- actor: claude-code
  id: 01m8gt21qptbrex5zpcbfwdjqa
  text: |-
    ### test — green
    - evidence: worktree HEAD fddd024e. `swift package update EditorKit` in IntegrationTests and ScreenshotTests. `swift build --build-tests`: IntegrationTests complete, ScreenshotTests complete, 0 errors; the nested packages set the footer only with `.messageFooter { ... }`, so the change of the environment value type (closure -> MessageFooter) needs no source change. Demo app: generate_xcodeproj.rb + xcodebuild Debug build: BUILD SUCCEEDED.
    - IntegrationTests (`timeout -s KILL 900 swift test`): 1100 tests in 164 suites passed, 230.8 s, 5 known issues (FontRoleExpectationsTests, expected). No fix, no commit.
    - Gallery (cache cleared, 47 tests passed) copied to scratchpad gallery-footer; compared with gallery-flat. Different PNGs: screens/thread-dark.png (mean 0.0266, large 0.00000, max 2/255, box x0-1519 y1297-1719) and screens/thread-light.png (mean 0.0099, large 0.00000, max 1/255, box y1311-1719): only the backdrop of the bottom bar, no row pixel changes. generated/GlassSnapshotTests/floating-notes-dark.png and floating-notes-reduce-transparency-light.png: mean 0.0023, large 0.00002, box x1502-1513 (scroll indicator; also seen in earlier runs). A second gallery run at HEAD is identical to the first, so the bar backdrop change is certain and comes from HEAD. Its cause is not known yet (probably the content under the bar).
    - next: /review
  timestamp: 2026-11-28T10:08:50.934677+00:00
- actor: claude-code
  id: 01m8gy5mn01akme6q64fdtcs6a
  text: |-
    ### review — findings
    - evidence: review sha 15d9bc5d..fddd024e; 2 findings (2 confirmed, 3 refuted) — Sources/AgentViewKit/Thread/TranscriptFlatRow.swift:385, Tests/AgentViewKitTests/Thread/TranscriptRowCacheSetupTests.swift:43
    - next: fix the 2 findings in worktree branch fix-grwk69d, then review again
  timestamp: 2026-11-28T11:20:42.912300+00:00
- actor: claude-code
  id: 01m8gyxxn8b2hz2wqhd2ny319r
  text: |-
    ### review — clean
    - evidence: fix commit d5061538 on branch fix-grwk69d (worktree .claude/worktrees/fix-grwk69d). swift test: 2108 tests / 262 suites and 59 tests / 12 suites pass, 0 compiler warnings. The new test fails under a mutation of the footer comparison (RED check). review sha 15519a17..d5061538: 0 findings (7 attempted). Both items of the 2026-11-28 05:08 findings are checked.
    - next: merge branch fix-grwk69d to main (not pushed, not merged)
  timestamp: 2026-11-28T11:33:58.568250+00:00
- actor: claude-code
  id: 01m8h03cxghkbj28cdtnfn7e6b
  text: |-
    ### review — clean
    - evidence: review sha 15519a17..d5061538 from the main checkout (2026-11-28 05:50). 3 files reviewed, 0 not reviewed. Counts: 0 findings, 0 confirmed, 0 refuted. All prior items are checked.
    - next: none. Card stays in done.
  timestamp: 2026-11-28T11:54:26.608692+00:00
position_column: done
position_ordinal: ffffffffbd80
title: Static message rows with a footer have a wrong height
---
Found in ^9ync5h3 (2026-11-28). `transcriptRowsHaveDefaultLook` does not look at `messageFooter`, and no chrome rule of `TranscriptRowChrome` has a footer. Thus in a host with a footer (the demo app sets `.messageFooter { MessageActions(entry:) }` in `SessionThreadColumn`), the cache gives each message row a height with no footer.

Probe (StaticRowHost, agent answer of one line, width 480, footer `MessageActions`): cache height 48 pt, static row 48 pt, real row 73 pt. The row jumps 25 pt when it becomes real, and the virtual stack places the rows below it at a wrong y.

## What
- [x] Decide how a footer enters the height: no cache for a thread with a footer, or a chrome rule for a footer of a known height (for example a kit footer API for `MessageActions`, whose height the probe measures).
- [x] When the footer has a rule, give the flat form of a message a chrome line for it (`TranscriptChromeLine`), so a message with `MessageActions` is one flat view while the rows move (today it keeps the views of its real row).

## Tests
- [x] Unit test: a message row with a footer has the same height in its static form and in its real form.

#perf

## Review Findings (2026-11-28 05:08)

> Scope: `review sha 15d9bc5d..fddd024e` — reviewed the diffs only — lines this change added or modified. 25 file(s) reviewed, 1 not reviewed.

> 1 file(s) not reviewed — no validator matched:
> - `ARCHITECTURE.md` — no validator matches this file

- [x] `Sources/AgentViewKit/Thread/TranscriptFlatRow.swift:385` `duplication/duplication` — The same `MessageActions.Context` initializer call, with the same four values (session, commandTarget, forkFromHere, groupsOff), is written twice in the changed set. A change to the Context fields must be made in both places, or the message row and its flat picture can show different buttons. Give `MessageActions.Context` one static factory that takes the four values, for example `static func make(session:commandTarget:forkFromHere:groupsOff:)`, or move the construction into one helper. Call it from both `MessageActions.context` and `TranscriptMessageActionsLine.body`, and delete the second copy. Keep the change inside the changed files. This is a small duplicate, so weigh the extra indirection against the drift risk.
- [x] `Tests/AgentViewKitTests/Thread/TranscriptRowCacheSetupTests.swift:43` `completeness/invariant-propagation` — The `changed` list varies the footer only to `.messageActions`. It never varies it to a custom footer, whose kind is `.custom`. A regression that maps `.custom` to the same stored value as `nil` or as `.messageActions` would keep the old cache and pass this suite. Add a `changed` entry whose footer is `MessageFooter { _ in Text(verbatim: "Custom") }` (or a `.custom`-kind footer built in a `@MainActor` context), so that the custom kind is also required to produce a different setup from `base`.
