---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8f80
title: 'Transcript row focus: test the focus wiring, guard the write, count the modifier'
---
Non-blocking findings of the review of ^ncd6pyn (main a505b9b7, 2026-12-08): (1) no test runs the new wiring: removing `.modifier(TranscriptRowFocus…)` or `initial: true` passes every test; add a test in a command scope that focuses the item scope of a row at rest, then mounts it again or starts a motion, and expects the row to stay real while it has the focus. (2) TranscriptRowElement.swift:402-404/:420: the doc says the modifier writes only when the focus changes, but `initial: true` writes on each mount; use `if hasFocus != isFocused { hasFocus = isFocused }`. (3) TranscriptRowElement.swift:404-424: the body of TranscriptRowFocus still re-runs per mounted row per scope mount (cheap, not counted); add a BodyEvaluationCounter key or a doc sentence on the accepted cost. (4) TranscriptStaticRow.swift:505-507: the itemScopeSegment doc still says "The row reads the focused command path"; name TranscriptRowFocus. #test