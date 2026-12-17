---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffee80
title: Live row animates on the render server, not per frame on the main thread
---
While a tool call or child agent is live, ShimmerView (Activity/ShimmerView.swift:116, TimelineView(.animation)) re-evaluates SwiftUI every frame, and RowHeader.swift:336 .liveSymbolEffect may too. Run loop never idles (TestudoApp XCUITest waits 60 s x3). Fix: Core Animation gradient/mask layer with repeating CABasicAnimation in a representable; Reduce Motion keeps the static form. Failing test first: a live row on screen for 1 s gives 0 body evaluations/display-link ticks on main after first layout (counter, not pixels). Check the symbol effect the same way. Number: main-thread CPU of an idle window with one live row, before/after.