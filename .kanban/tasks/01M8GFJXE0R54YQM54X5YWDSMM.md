---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8gv1x4k60fcmym5jgq1n1yb
  text: |-
    Research (2026-11-28):
    - The harness rows: recorded session 01M4PF8QH2HSSYSSJS6JVAW9B2 (django__django-14608), the whole transcript plus 50 synthetic turns, width 876, gives 312 rows: 289 flat, 23 old form (21 terminal, 1 user message, 1 agent message). A probe with the suffix of one page (200 rows) or the default picture bound (128 MiB) gives other counts: with the default bound, the worker drops far pictures, so a count must raise the bound.
    - The 21 terminals: each has no command ("Terminal" label), plain output with a picture. Only the chrome stops them: the header is a line of a symbol and narrowed labels, and the exit label has no chrome line.
    - User message: "Description\n\t \n\t\t(last modified by ...)\n\t \n" — a real indented code block after a blank line. `StaticMarkdownPicture.drawsLine` rejects each line that starts with a tab or four spaces.
    - Agent message: the `<` is in an inline code span (`<ul class="errorlist nonform">…</ul>`). `StaticMarkdownPicture.unsupportedMarks` rejects each `<`.
    - Exploration (a temporary switch that let `draws` accept each text, now removed): the EditorKit picture is in the RowPixels limits against the real row, light and dark, user and agent, for indented code (spaces, tab, in a list item), an HTML tag in a code span, an inline HTML tag, an HTML block, `<details>`, `<br>`, an autolink, a mail autolink and a plain `<`: mean 0.001 to 0.25, large part 0.0, height equal. So EditorKit draws them now; the two source rules are stale. No EditorKit request is necessary.
  timestamp: 2026-11-28T10:26:14.803575+00:00
- actor: claude-code
  id: 01m8gwwd6nhbjtxqp7apc9te17
  text: |-
    ### implement — changed
    - evidence: commit f69a7d3f (22 files). New flat kinds: terminals (header line from label heights, exit label, terminal frame under the parts), expanded tool calls with JSON blocks, text and command output (header + exit label). Markdown: indented code and `<` now pictured (stale source rules removed).
    - parity (flat vs real, RowPixels mean / large part, light-dark): terminal 0.045/0.0006, untitled 0.034/0.0005, in folder 0.37-0.41/0.004, long command (wraps, signal) 0.039-0.042/0.0005, commandOutput 0.41-0.48/0.005, commandOutputLong 0.26-0.30/0.003 (real JSON not parsed yet in the compare), userIndentedCode 0.0017/0, agentCodeSpanTag 0.0057/0. Height difference 0 pt (heightTolerance 0.5). Real-row bodies on enter: 0 for each; flick of 60 terminals: 0.
    - harness count: 312 rows, 312 flat, 0 old form (before: 23 = 21 terminal, 1 user, 1 agent). The other three recorded sessions + 50 turns: also all flat.
    - tests: 39 new/changed tests 5 times alone, green; root swift test 2111 + 59 tests, 0 issues.
    - left: diff (needs EditorKit `render(diff:)` and a path chip line), output with ANSI colors (code picture draws no color run), plan, error, compaction and session message chrome, tool calls with location chips / child session (uncovered by the rule).
    - next: /review
  timestamp: 2026-11-28T10:58:11.797379+00:00
- actor: claude-code
  id: 01m8h3qst6wd0v8g2bfcdqe9sf
  text: |-
    ### merge — changed
    - evidence: merge commit 03d9595b (local main into f69a7d3f). Conflicts: TranscriptRowHeights.Result keeps both `labelHeights` (^5ywdsmm) and `editorInputs` (^y4ym5m4); StaticRowHost keeps `awaitParse(ofModel:)` and `textModel`; ARCHITECTURE.md takes main's paragraphs, then the ^5ywdsmm edits again.
    - tests: 39 new/changed tests 5 times alone, green; root swift test 2140 + 59 tests, 0 issues.
    - note: a scratchpad script with a shared name was overwritten by another session; the runs use a script with a unique name.
    - next: /review
  timestamp: 2026-11-28T12:58:00.902995+00:00
- actor: claude-code
  id: 01m8h69370ty0k5b9tkeyz5ffb
  text: |-
    ### implement — stuck (rest hitches of 03d9595b)
    - evidence: two new tests check the Core Animation animations of the layer tree (`layer.animationKeys()`): each flat row kind made real at rest (StaticRowHost), and a live flick of 60 terminals then rest plus 3 frames of the queue (MovingThread). Both pass on 03d9595b: no layer animation in the unit hosts. No `withAnimation`, `.animation(_:value:)` or `.transition` is on the swap path (AgentViewKit thread, terminal, output, block frame; EditorKit SwiftUI/commands UI).
    - So the unit hosts (windows that are never ordered in) do not reproduce the render-server frames. The tests were not RED, so no fix is committed; the test changes stay uncommitted in the worktree.
    - next: a person decides: a hosted run with an ordered window (IntegrationTests) or a trace with the Core Animation instrument, to name the animating layer.
  timestamp: 2026-11-28T13:42:24.736493+00:00
- actor: claude-code
  id: 01m8hpzq4g0daq4tyfgwtg7qcn
  text: |-
    ### closed — will not do (user approved, 2026-11-28)
    - evidence: release flick with a real scroll (gesture events, 21 SwiftUI scroll phases, 20,646 pt), 4 rounds each: main 95627ced 1847 ms, 15.8 hitches, 142 ms hitch sum; a8642021 (all rows flat on main + no hover on flat moving rows) 1890 ms, 16.8 hitches, 150 ms, one 25 ms hitch. No gain; it also adds a render-server animation at rest (not found in unit tests).
    - the work stays on branches worktree-agent-acb92d64a9d4b232c (03d9595b) and zqflat (a8642021); not merged.
  timestamp: 2026-11-28T18:34:23.248811+00:00
position_column: done
position_ordinal: ffffffffc380
title: Flat moving rows for diffs, outputs and the other row kinds
---
Follow-up of ^9ync5h3 (2026-11-28). The flat form (`TranscriptFlatRow`) covers user and agent messages (prose and code fences), closed thoughts and closed tool calls. These rows still keep the views of their real row in their static form, so each one builds and measures its real chrome when it comes into a moving list:

- A diff (expanded tool call with a diff): EditorKit has no off-main picture of a diff (only `EditorLayoutMeasure.render(markdown:...)` and `render(code:...)`), so the diff slot shows `StaticCodeText`, and the row has no picture of each text part. Needs EditorKit work: a `render(diff:...)` with the lanes, the change bars and the folds of the diff view.
- An expanded tool call body: the JSON blocks (`Input`, `Output`) have no chrome line, and a command output has no chrome line for its command line and its exit label.
- Terminal, plan, error notice, compaction notice, session message: no chrome line (their rules use lines of views side by side and narrowed labels, which `TranscriptFlatRowPlan` does not place).
- An output with ANSI color runs: no picture (the code picture draws no color run).

## What
- [ ] EditorKit: an off-main picture of a diff, then a picture part for the diff slot.
- [ ] Chrome lines for the body of an expanded tool call (JSON block headers with their titles, the command output header and exit label).
- [ ] Chrome lines (or line placement) for terminal, plan, error, compaction and session message rows.

## Tests
- [ ] For each new kind: a row that enters while moving builds no view of its real row, and a pixel test of the flat row against the real row (light and dark) in the `RowPixels` limits.

#perf