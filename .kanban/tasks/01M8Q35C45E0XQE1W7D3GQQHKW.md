---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8q4bjpq10pbv2wsn33syjme
  text: |-
    ### implement — stuck
    - What I did: I read session-history.json of the session (read only). The 13 entries are: 1 user message (text), 5 pairs of a thought (many text chunks) and a completed tool call (a tool_call_update only, with name, title, rawInput and one text block, no kind), 1 last thought (Markdown lists), 1 agent answer (Markdown: bold, bullet lists, numbered list; no table, no code fence). The fixture `RecordedSessionTranscript` has the same kinds of blocks.
    - Uncovered rows: none. Each entry gives a covered `TranscriptRowContent.Kind` (collapsed thoughts, collapsed tool calls, text messages). With a store of the expanded blocks, the cache knows an exact height of each row.
    - Bench cause found by reading: the bare bench (`ScrollProfileBench`, variant `bare`) shows `ConversationView(session:)` with no `\.expandedBlocksStore`, so `TranscriptStaticRowHeights.makeCache` gives no cache (only measured heights). The spike set `.environment(\.expandedBlocksStore, ExpandedBlocksStore())` (comment in spike-rest ScrollProfileHarness: "Without it, ConversationView makes no height cache"). This is a difference between bare and spike, but it does not explain the mounts: see below.
    - Rows that mounted live editors in motion (headless): none. Measured with a temporary probe that counts each new EditorKit `LaneHostView` in the window after each step (the class of the bench counter "editorIn"), 4 flicks top to bottom and back, live steps of 80 pt:
      - bare (no cache), 480x600: 0 mounts; with store (cache): 0 mounts.
      - bare and store at 1400x800 (the bench window): 0 mounts. The scroll range there is only 228 pt (bare) / 195 pt (cache), so the bench flicks hit the ends of the list again and again (elastic bounce).
      - steps past the ends (overshoot 120 pt): 0 mounts.
      - unphased steps (idle phase, free steps with a frame between): 1 mount (the user message row in the first step, which is not a motion yet by design of ^5tkkb4g). Not 151.
      - At each step only 1 LaneHostView is in the window (the answer); it stays the same view.
    - Conclusion: the headless model of AVK (MovingThread, ManualFrames, live-scroll notices) does not give the 151 "editorIn" events. The cause must be in a part that the headless tests do not model: real scroll-wheel phases with elastic bounce at the ends of a short range, the display link, the still cursor over the list (hover), the live resumed session model, or EditorKit itself (for example LaneHostView leaving and entering the window inside the editor while the clip view moves). I cannot find it without a windowed run, which this task does not allow.
    - Commit faa5538e (worktree agent-a1dbbd293b2a2946d): fixture + 2 tests (`noEntryOfTheSessionIsUncovered`, `flicksOfABareThreadMountNoEditor`). Both were green at the first run, so they are not RED tests; they record the finding.
    - swift test: 2261 tests, 12 issues, all in DemoAgentTests / RecordedSessionsAgentTests / RecordedNestedResumeTests: `profile "small" did not resolve` (no profile of the skills marketplace on this machine). Not related to this change.
    - next: a person decides. Proposal: run the bare bench one time with a counter of `LaneHostView` In/Out per row (stack of the view) and of the scroll phases, or with the store set as in the spike, to see whether the mounts come from the bounce at the ends, from hover, or from EditorKit.
  timestamp: 2026-11-30T21:04:15.575168+00:00
- actor: claude-code
  id: 01m8s0a0yncrhmf6n7h1v6b3gw
  text: |-
    ### implement — changed (2026-12-01)
    - The 151 mounts are gone. The harness counter `editorIn` (new EditorKit editor views) over 7 flicks of the bench:
      - bare, Monday Stocks, AVK 2c2b0942 (2026-11-30 22:22–22:28, 6 rounds): 1 → 2 (one new editor), not 1 → 151.
      - bare, jensen, same build (6 rounds): 3 → 6.
      - full, Monday Stocks, AVK 8a0d2739 (2026-12-01 04:25): 13 → 14.
    - Thus the fault came from a build before the later scroll fixes (the row decoration ^gf3m4df, the flat rows, and the height cache), not from the session entries. The headless model already showed 0 mounts.
    - The headless tests of commit faa5538e were on a deleted worktree branch only. They are now on main as b755869d (`RecordedSessionFlickTests.noEntryOfTheSessionIsUncovered`, `flicksOfABareThreadMountNoEditor`). They prove both acceptance criteria: no entry of the session is uncovered, and flicks mount no new editor.
    - next: a full `swift test` after the Testudo END, then review.
  timestamp: 2026-12-01T14:31:59.189547+00:00
- actor: claude-code
  id: 01m8s2knzg12be7akrh0h8cbgc
  text: |-
    ### review — findings
    - evidence: review sha b755869d~1..b755869d; 2 findings (2 confirmed, 1 refuted) — Tests/AgentViewKitTests/Thread/RecordedSessionTranscript.swift:45 (swift/immutability), Tests/AgentViewKitTests/Thread/RecordedSessionTranscript.swift:63 (reuse/reuse)
    - next: implement the 2 items in the "Review Findings (2026-12-01 09:09)" section. Remove each cause from the whole file. Then review again. The acceptance and test items stay open until the review is clean.
  timestamp: 2026-12-01T15:12:12.784286+00:00
- actor: claude-code
  id: 01m8s2vmezw4xfm0vky5nhjhje
  text: |-
    ### review — clean
    - evidence: `review sha 8258c9b0~1..8258c9b0` gave 0 findings (7 files attempted, 0 failed; 6 `.kanban/` files are excluded by `.reviewignore`). The 2 findings of the 09:09 section are fixed in 8258c9b0: `items(in:)` builds the items with `flatMap` and `let` values, and the copy of `chunk(_:id:)` is deleted, so the code uses `FlickTranscript.chunk`. The acceptance items and test items are checked with the evidence on the card.
    - next: done.
  timestamp: 2026-12-01T15:16:33.375874+00:00
position_column: done
position_ordinal: ffffffffdf80
title: Live editors mount again and again while a real transcript scrolls (bare bench)
---
## What
From ^tkd007j (real-host bench, 2026-11-30, variant "bare" = `ConversationView(session:)` alone on the "Monday Stocks" session, 13 entries, 1400x800 window): over 7 flicks an EditorKit editor view appeared 151 times (harness counter `editorIn` 1 → 151), against 5 in the synthetic spike. The profile shows `EditorInputTextView.layout` (NSTextView viewport layout) about 100 ms and layer drawing about 360 ms more than the spike. Rows that move should be still pictures with the height cache (`TranscriptStaticRow*`, `TranscriptRowMotion.swift`), so live editors should not mount while the list moves.

Find why, and remove the cause:
1. Read the session entries: `/Users/wballard/github/swissarmyhammer/.briefs/scroll-bench/sessions/01M8P5NFGMSC40ZVXSDP5NY2SJ/transcript.jsonl` (read only; Testudo session-log format, the agent messages have Markdown with tables and code). Build the same entries in a headless test (`TranscriptEntry` values with the same content blocks).
2. Find which rows are not covered by the cache (`TranscriptRowContent.Kind.uncovered`, rules in `Sources/AgentViewKit/Thread/TranscriptRowContent.swift:13`), and which rows mount a live editor while the thread is in motion.
3. Make those rows covered (a still picture and an exact cached height), or keep the mounted editor alive across the motion so it does not mount again.

## Acceptance Criteria
- [x] A headless test with the entries of the session shows which rows are uncovered; after the fix none of the messages of the session is uncovered (or the card says why one must stay so).
  - Evidence: `RecordedSessionFlickTests.noEntryOfTheSessionIsUncovered` passes on 8258c9b0.
- [x] A headless test: moving the rows of such a thread through the window mounts no new live editor while the motion lasts.
  - Evidence: `RecordedSessionFlickTests.flicksOfABareThreadMountNoEditor` passes on 8258c9b0. The bench counter `editorIn` shows that the 151 mounts are gone: 1 → 2 over 7 flicks (bare Monday Stocks), 3 → 6 (jensen), 13 → 14 (full). Refer to the card comment "implement — changed (2026-12-01)".

## Tests
- [x] New tests in `Tests/AgentViewKitTests/Thread/` as above; RED first.
  - Note: The tests were not RED first. The fault did not occur in a headless run. The card history gives the reason.
- [x] `swift test` is green.
  - Evidence: full `swift test` on 8258c9b0 is green, 2294 + 58 tests. Two full runs on b755869d were also green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #scroll-perf

## Review Findings (2026-12-01 09:09)

> Scope: `review sha b755869d~1..b755869d` — reviewed the diffs only — lines this change added or modified. 2 file(s) reviewed, 0 not reviewed.

- [x] `Tests/AgentViewKitTests/Thread/RecordedSessionTranscript.swift:45` `swift/immutability` — The function `items(in:)` builds the session with a `var` accumulator. The array is mutable for the whole body, and a reader must read the loop at lines 48-51 to learn the final value. The rule asks for `map`, `flatMap` or a similar construction that yields a `let` value. Write `let items: [PreviewTranscriptItem] = [userItem] + (0..<toolTurns).flatMap { turn in thought(turn, in: name) + [toolCall(turn, in: name)] } + thought(toolTurns, in: name) + [answerItem]`, with the user item and the answer item bound to `let` constants first. Keep the returned value the same.
- [x] `Tests/AgentViewKitTests/Thread/RecordedSessionTranscript.swift:63` `reuse/reuse` — The new static func chunk(_:id:) rebuilds a ContentChunk with one text block. A helper with the same behavior already exists in the test helpers. It should call that helper, not keep a second copy that can drift. Delete chunk here and call FlickTranscript.chunk (or move the shared helper to one place that every test target can use). Keep one canonical implementation.
