---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9480
title: The hosted waits wait on facts, not on settle(until:) (EditorKit ^x45d67y)
---
EditorKit 971cdc68 deprecated settle(until:) and waitUntil. Done 2026-12-08: AgentViewKit main cda2bc31 moves all 13 calls (5 hosted suites) to waits on facts (observed values, PreviewLoadLog, settle(passes:), and a run-loop-observer helper RenderedMount.renderUntil for layout facts). 43 hosted tests pass on m5u1. EditorKit told "no call left". #test