---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9780
title: Use EditorKit's shared renderUntil; remove the local RenderedMount.renderUntil
---
EditorKit takes AgentViewKit's run-loop-observer wait for layout facts into EditorTestSupport (EditorKit card, 2026-12-08). When its commit lands: pin it, replace IntegrationTests/Tests/IntegrationTests/Helpers/RenderedMount.swift renderUntil(within:_:) with EditorKit's, run the 5 hosted suites once (PromptEditorHeight, ContentSizedBlocks, DiffGrowth, DiffRendererDefault, ClientModelInspection). #test