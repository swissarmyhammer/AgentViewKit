---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8pcqd8kaz8czaps5tnbqg68
  text: |-
    Research (implement step):
    - No single shared filtered array exists. Each reader reads `session.transcript` itself: ConversationView (list count, lastRowKey, placements, scroll(to:), noteLastItem), TranscriptRowStack + TranscriptRowWindow (geometry and slots), TranscriptRowIndex (positions), TranscriptRowHeightsFeed / TranscriptStaticRowHeights (cache feed), ThreadMinimapView (ticks), TranscriptSearch / TranscriptSearchDriver (hits). `SessionModel` is in FoundationModelsACPClient, so the kit cannot add a stored filtered array to it.
    - Plan: one filter rule (`[TranscriptEntry].hiding(_:)`, keyed on a new `TranscriptEntry.kind`) and one environment value (`hiddenTranscriptEntries`). Each reader applies the same rule. The row index keys its cache on the hidden set too.
    - ModelChangePlacements: a notice after a hidden entry moves to the shown entry before it (else to the start), so a line never goes with a hidden row.
    - Anchor: TranscriptRowStack.apply already moves the offset to keep the first laid-out row in view. When the hidden set removes that row, the anchor must be a row that stays in the new geometry.
    - Test helper: MovingThread gets an observable hidden set (HiddenEntryKinds) so a test can change the set after mount.
  timestamp: 2026-11-30T14:11:17.395826+00:00
- actor: claude-code
  id: 01m8pe2x39x1wmgy1d04kdtxmv
  text: |-
    Discoveries and a failed approach:
    - No single shared filtered array exists in the kit. The single place is the filter rule `[TranscriptEntry].hiding(_:)` plus the environment value `hiddenTranscriptEntries`. Each reader (row stack and window, ConversationView counts, TranscriptRowIndex, height cache feed, minimap, search, ModelChangePlacements) reads the transcript through that rule.
    - FAILED: keep the anchor with the offset move of TranscriptRowStack.apply (with the anchor picked among rows that stay, and a one-pass wait). When the set removes most of the content, the scroll view clamps the old offset to the new end before it applies the new `y` position. The clamp pins the manager, and the follow anchor holds the bottom. SwiftUI never applies the `y` write. Do not try again.
    - DONE: on a change of the set, ConversationView jumps (showItem) to the first row in view that stays shown, as Load Earlier keeps its anchor. A list that follows the bottom stays there. The stack moves no offset for a change of the set (the geometry carries its hidden set; the window filters with the set of its geometry).
    - `TranscriptEntryKind`, `kind` and `hiding` are `nonisolated`: the module default is main actor, and the geometry is nonisolated.
    - TranscriptStaticRowHeights.swift change is small (one property, `noteHiddenEntries`, one filter in `feed()`, one env read and one onChange in the feed modifier) for the merge with the `.toolCallOutputHidden` work.
  timestamp: 2026-11-30T14:35:02.633903+00:00
- actor: claude-code
  id: 01m8pe3adgfw3hd3t4qpag6yyq
  text: |-
    ### implement — changed
    - evidence: commit 9f93b2c3 on branch worktree-agent-ab0187903327ea3f9 (worktree /Users/wballard/github/swissarmyhammer/AgentViewKit/.claude/worktrees/agent-ab0187903327ea3f9). 10 files: Sources/AgentViewKit/Thread/HiddenTranscriptEntries.swift (new), ConversationView.swift, TranscriptRowStack.swift, TranscriptEntryLookup.swift, ThreadMinimapView.swift, TranscriptSearch.swift, TranscriptStaticRowHeights.swift, Items/ModelChangeNoticeView.swift, Tests/AgentViewKitTests/Helpers/MovingThread.swift, Tests/AgentViewKitTests/Thread/HiddenTranscriptEntriesTests.swift (11 tests). RED seen first (missing API compile failure; anchor test failed with the keep turned off). `swift test` (headless main package): 2251 tests in 277 suites passed, 58 tests in 12 suites passed, no source warnings.
    - next: /review. Not pushed, not merged.
  timestamp: 2026-11-30T14:35:16.272690+00:00
- actor: claude-code
  id: 01m8pege23tws79dsankqg290p
  text: |-
    ### review — findings
    - evidence: review sha 6ad1dec0..9f93b2c3; 4 findings (4 confirmed, 10 refuted) — Sources/AgentViewKit/Thread/ConversationView.swift:632, Sources/AgentViewKit/Thread/ConversationView.swift:1011, Sources/AgentViewKit/Thread/TranscriptSearch.swift:319, Sources/AgentViewKit/Thread/TranscriptSearch.swift:332
    - next: implement the 4 open findings, then review again. The finding at TranscriptSearch.swift:319 refers to a finding for line 316 that is not in the report. Remove the repeated onChange call with one shared trigger.
  timestamp: 2026-11-30T14:42:25.987044+00:00
- actor: claude-code
  id: 01m8pfb9at4jnjcvby6nwxp6jf
  text: |-
    ### implement — changed
    - evidence: commit 808a5bec on branch worktree-agent-ab0187903327ea3f9 (after a fast-forward merge of main d926cb9d). Corrects the 4 findings of 2026-11-30 08:36: start lines show when every entry is hidden (new test `aThreadWithEachEntryHiddenStillShowsAStatusLineAtTheStart` hides `TranscriptEntryKind.allCases`, RED first); one helper `shownPosition(ofRowKey:)`; one change trigger `TranscriptChange` in TranscriptSearchDriver; the shown entries are built once in each body and passed (TranscriptSearch.show(_:in:) and transcriptChanged(in:) now take the shown entries; 24 test calls in 4 files updated). Full headless `swift test`: 2259 tests in 279 suites passed, 58 tests in 12 suites passed, no source warnings.
    - next: /review again.
  timestamp: 2026-11-30T14:57:05.882965+00:00
- actor: claude-code
  id: 01m8pfg2yz809z9yzdehk8pyae
  text: |-
    ### review — findings
    - evidence: review sha d926cb9d..808a5bec; 4 findings (4 confirmed, 0 refuted) — Sources/AgentViewKit/Thread/TranscriptSearch.swift:302, :305, :308, :312 (code-hygiene/dead-code-swift, assignOnlyProperty).
    - next: Remove the assign-only properties `session`, `count`, `hidden` and `foundRowKeys` in TranscriptSearch.swift, or make the code read them. Then review again.
  timestamp: 2026-11-30T14:59:43.199356+00:00
- actor: claude-code
  id: 01m8pfqe096m9919rngd3yc45d
  text: |-
    ### review — clean
    - evidence: review sha c3967ab3..1315701b — 0 findings (0 confirmed, 0 refuted, 7 attempted, 0 failed); 1 file reviewed. All 8 prior findings are checked.
    - next: none. The card is in done.
  timestamp: 2026-11-30T15:03:43.881573+00:00
position_column: done
position_ordinal: ffffffffd180
title: Hide transcript entry kinds in the thread (.hiddenTranscriptEntries)
---
## What
Brief: /Users/wballard/github/swissarmyhammer/.briefs/chat-filters/AgentViewKit-chat-filters-2026-11-30.md, item 1 (from TestudoApp ^5pmy2f6).

Add `public enum TranscriptEntryKind: Hashable, Sendable` (at least `.thought`; one case for each entry kind is better) and `public func hiddenTranscriptEntries(_ kinds: Set<TranscriptEntryKind>) -> some View` with an environment value.
- The thread uses a filtered entry array: `Sources/AgentViewKit/Thread/TranscriptRowStack.swift` (geometry and mounted slots), `Sources/AgentViewKit/Thread/ConversationView.swift` (counts), `ThreadMinimapView.swift` (ticks), `TranscriptSearch.swift` (hits).
- A hidden entry has no element, no list spacing, no minimap tick and no search hit.
- A change of the set keeps the scroll anchor.
- The static row height cache stays exact.

## Acceptance Criteria
- [x] `.hiddenTranscriptEntries([.thought])` gives a thread with no row and no gap for each `ThoughtEntry`.
- [x] The minimap and the search do not show hidden entries.
- [x] A change of the set keeps the row in view.

## Tests
- [x] Headless tests in `Tests/AgentViewKitTests/Thread/`: row count and stack height with thoughts hidden equal the thread with no thoughts; no minimap tick; no search hit; anchor kept.
- [x] `swift test` is green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #chat-filters

## Review Findings (2026-11-30 08:36)

> Scope: `review sha 6ad1dec0..9f93b2c3` — reviewed the diffs only — lines this change added or modified. 10 file(s) reviewed, 0 not reviewed.

- [x] `Sources/AgentViewKit/Thread/ConversationView.swift:632` `completeness/public-output-contract` — When every transcript entry is hidden, body shows the empty state and not the list. The list is the only place that calls startLines(placements.lines(at: .start)). A modelChanged notice placed before the first entry is therefore not shown at all. Before this change, that path was reached only for an empty transcript. Hiding kinds now reaches it for a transcript that still has notices, so a status line is silently dropped. When shownTranscript is empty but placements.lines(at: .start) is not empty, still draw those start lines above the empty state, or state in the change that a notice is hidden with the entries. Add one test that hides every kind of a transcript that has a modelChanged notice, and asserts the notice still shows.
- [x] `Sources/AgentViewKit/Thread/ConversationView.swift:1011` `duplication/duplication` — The call rowIndex.position(ofRowKey:in:hiding:) with the same three arguments is written out again at five places in this file. Each site must pass hiddenEntries by hand. If one site omits or changes the hiding argument, its position no longer matches the shown entries. Copies of this rule can drift apart. Add one private helper on ConversationView, for example rowPosition(ofRowKey:), that calls rowIndex.position(ofRowKey:in: session, hiding: hiddenEntries). Call the helper at all five sites.
- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:319` `duplication/duplication` — This onChange block repeats the call of the block at line 316. See the finding for line 316. Use the single shared trigger that the finding for line 316 proposes.
- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:332` `duplication/duplication` — The expression session.transcript.hiding(hiddenEntries) is written again here, although the same value is already built at lines 328 and 305 in this body. Each copy is a separate place to change. Compute `let shownTranscript = session.transcript.hiding(hiddenEntries)` once in body, and pass that value to openCurrentHit and announceCurrentHit.

## Review Findings (2026-11-30 08:57)

> Scope: `review sha d926cb9d..808a5bec` — reviewed the diffs only — lines this change added or modified. 8 file(s) reviewed, 0 not reviewed.

- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:302` `code-hygiene/dead-code-swift` — var.instance `session` is assignOnlyProperty.
- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:305` `code-hygiene/dead-code-swift` — var.instance `count` is assignOnlyProperty.
- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:308` `code-hygiene/dead-code-swift` — var.instance `hidden` is assignOnlyProperty.
- [x] `Sources/AgentViewKit/Thread/TranscriptSearch.swift:312` `code-hygiene/dead-code-swift` — var.instance `foundRowKeys` is assignOnlyProperty.
