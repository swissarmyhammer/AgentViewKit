---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffff980
title: The donut of the context use popover is centered
---
The user (2026-12-04, with a screenshot of the popover of the context gauge): "graph should be centered".

## What

The popover of the context gauge (`ContextUsagePopover`, `Sources/AgentViewKit/StatusLine/ContextUsagePopover.swift`) shows the title, the donut and the legend in one `VStack(alignment: .leading, spacing: editorStyle.spacing.m)` with `.fixedSize()` (`body`). The donut (`donut(_:palette:)`) has the fixed frame `donutSize` (160 pt). The title (for example "20,442 of 262,144 tokens (8%)") and the legend rows (for example "Agent and Skill Instructions  0") are wider than 160 pt, so the popover is wider than the donut, and the donut stands at the leading edge. The user wants the donut centered in the popover.

Approach: center the donut horizontally in the width of the popover, and keep the title and the legend at the leading edge. Under `.fixedSize()` the stack proposes no width to its children, so `.frame(maxWidth: .infinity)` on the donut alone does not center it. Use a layout that centers the donut in the width of the widest part. For example, the stack keeps `.leading` and the donut gets a horizontal alignment guide that puts its center on the center of the stack (a custom `HorizontalAlignment`), or the stack is `.center` and the title and the legend are left-aligned by a shared alignment. Pick the simplest layout that the test proves. Do not change `donutSize` or the look of the chart.

- [ ] Write the failing test in `Tests/AgentViewKitTests/StatusLine/ContextUsagePopoverTests.swift`.
- [ ] Center the donut in `ContextUsagePopover.body`, and keep the title and the legend at the leading edge.
- [ ] Update the doc comment of `ContextUsagePopover` (ASD-STE100), so it tells that the donut is centered.
- [ ] Regenerate the gallery image `status-bar-context-popover` (the `ScreenshotTests` package; `ReviewGalleryScreen.statusBarContextPopover`, fixture `StatusBarContextPopoverGalleryFixtures`) in light and dark, and look at it.

## Acceptance Criteria

- [ ] In the popover of `ContextUsageChartTests.usage`, the horizontal center (midX) of the element `ContextUsagePopover.donutIdentifier` is the horizontal center of the content of the popover (the union of the frames of the title, the donut and the legend rows), within 0.5 pt.
- [ ] The title (`ContextUsagePopover.titleIdentifier`) keeps its leading edge at the leading edge of the content, within 0.5 pt.
- [ ] The donut keeps its size of `ContextUsagePopover.donutSize` in each dimension.
- [ ] The existing tests of `ContextUsagePopoverTests` pass with no change.

## Tests

- [ ] Add `theDonutIsCenteredInThePopover()` to `Tests/AgentViewKitTests/StatusLine/ContextUsagePopoverTests.swift`. It lays out `Self.popover(ContextUsageChartTests.usage)` with `ControlProbe.host(_:size:_:)` (a window that is never ordered in), reads the `accessibilityFrame()` of the donut, of the title and of each legend row element, and expects the criteria above. It fails on the current code: the donut midX is near the leading edge.
- [ ] Run `swift test --filter ContextUsagePopoverTests` at the package root: all tests pass. Then run the root `swift test`: all tests pass.
- [ ] Run `swift test --filter thePageShowsEachKeyScreenAndEachRecordedSnapshot` in `ScreenshotTests/` (`ReviewGalleryScreenTests`, which records each `ReviewGalleryScreen` case, `status-bar-context-popover` included): it passes and writes the new image.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.