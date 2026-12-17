---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffed80
title: 'A flat row knows from its content whether it can be drawn flat: remove RendererPlaceholder.isIn (a per-row pixel scan on the scroll path)'
---
Sources/AgentViewKit/Thread/TranscriptFlatRow.swift: RendererPlaceholder.isIn scans the bitmap that ImageRenderer produced for its yellow placeholder, after rendering. Replace with a decision from the view's type/content BEFORE rendering (which row kinds/content can ImageRenderer draw: views with NSViewRepresentable/AppKit-backed parts draw a placeholder), so no per-row pixel pass on the scroll path and no breakage when the placeholder's look changes in an OS update. Failing test first (structural: the decision per content kind). Report one number: the time of one flat-row render before/after from the existing perf test (PerformanceTests). #thread #perf