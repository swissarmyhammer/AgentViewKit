---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sdf5mceashqd0nq0p6dcq6
  text: |-
    ### change of the spec (user, via testudoapp-4f, 2026-12-01)
    "the content use should be 'on by default'": before the first `usage` update, the gauge shows EMPTY (0%), not nothing, so it is always visible. This replaces "nothing when the session has no usage" in the What and in the criteria: with no usage, the span is a gauge with the fraction 0 and the accessibility value "0% of context used".
  timestamp: 2026-12-01T18:21:59.308800+00:00
- actor: claude-code
  id: 01m8sdw5zedcrcegg64p8jhwf1
  text: |-
    ### research
    - `StatusLineSpan.Content` gets the case `gauge(fraction:)`. The span factory `StatusLineSpan.gauge(fraction:_:)` clamps to 0...1 (NaN gives 0).
    - Without usage, the renderer gives only the `gauge` reference. Thus the default format `$symbol $percentage%` still shows nothing (no value in the format), and `$gauge` shows an empty gauge in the style of the first threshold (green at 0%).
    - The macOS `Gauge` with `.accessoryCircularCapacity` has a fixed size of 58 x 58 pt (measured with NSHostingView.fittingSize; `.controlSize(.mini)` and a smaller proposal do not change it). The view must scale it down to the height of one line.
    - The module element of the line is `.accessibilityElement(children: .combine)`; the test reads the value of that element.
  timestamp: 2026-12-01T18:29:05.646038+00:00
- actor: claude-code
  id: 01m8ses8q0jkfsnpk4tg3bmvge
  text: |-
    ### implementation landed (8a6e856f)
    - New public API: `StatusLineSpan.Content.gauge(fraction:)`, `StatusLineSpan.gauge(fraction:_:)` (clamps to 0...1; NaN gives 0), `StatusLineSpan.accessibilityValue` ("<n>% of context used" for a gauge, nil for other runs). `ContextModule.references` now has `gauge`. `plainText` of a gauge is the percentage, such as `42%`.
    - Without usage (or size 0), only `$gauge` has a value: an empty gauge in the style of the first threshold (green). The default format shows nothing, as before. The presets did not change.
    - View: `StatusLineText` draws a part with a gauge as an HStack of text segments and `StatusLineGauge` views. The macOS `accessoryCircularCapacity` style has a fixed side of 58 pt, so the view scales it to the icon side of the line. A test measures the 58 pt side.
    - Did not work: `.accessibilityValue` on the Gauge alone. The combined module element then gave the raw value "0.42". `.accessibilityElement(children: .ignore)` on the gauge before the value gives "42% of context used".
    - New localized key in Localizable.xcstrings: `%lld%% of context used`.
    - ARCHITECTURE.md was not changed (^trcbb4x can edit the same paragraph). It can get one clause: "a `$gauge` span is a SwiftUI Gauge".
  timestamp: 2026-12-01T18:44:58.720835+00:00
- actor: claude-code
  id: 01m8sesbc0nxd3f8z7c3mp8fsn
  text: |-
    ### implement — changed
    - evidence: commit 8a6e856f; 6 files — Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift, StatusLineModules.swift, StatusLineView.swift, Sources/AgentViewKit/Resources/Localizable.xcstrings, Tests/AgentViewKitTests/StatusLine/StatusLineGaugeTests.swift, StatusLineGaugeViewTests.swift; `swift test`: 2294 tests in 286 suites passed (+58 in 12 suites), 0 failures; new gauge tests 19 (RED first: 17 failed before the code).
    - next: review
  timestamp: 2026-12-01T18:45:01.440565+00:00
- actor: claude-code
  id: 01m8sfgxyjcvjypj1x0y2wycjy
  text: |-
    ### review — findings
    - evidence: review sha 8a6e856f~1..8a6e856f; 1 finding (1 confirmed, 1 refuted) — Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift:82 (completeness/invariant-propagation: the gauge percentage and the text percentage use different rounding; used=29, size=200 gives "15%" in the text and "14%" in the gauge). Localizable.xcstrings: no validator matched. Full swift test on merged main 50a4a886: green, 2343 + 58.
    - next: implement the fix from the checklist item; then review again.
  timestamp: 2026-12-01T18:57:54.130409+00:00
- actor: claude-code
  id: 01m8sgg37ncbyhmwwfjfwgqw47
  text: |-
    Review finding of 2026-12-01 12:51 is fixed.
    - RED: `theGaugeOfAHalfwayUseHasThePercentageOfTheText` (used=29, size=200) failed: the gauge gave "14% of context used".
    - GREEN: the span content is now `.gauge(fraction:percentage:)`. The renderer makes the gauge with `StatusLineSpan.gauge(used:size:_:)`, which takes its percentage from `StatusLineRenderer.percentage(used:size:)`, the rule of the `$percentage` text. The plain text, the accessibility value and the view (`StatusLineGaugeSegment.gauge(fraction:percentage:style:)`, `gaugeAccessibilityValue(percentage:)`) use that integer. `gauge(fraction:_:)` stays, and computes the percentage of the clamped fraction.
    - Changed behavior: above the size of the context window, the fraction stays 1 (full gauge), but the percentage is the number of the text (for example 200%). The test `theGaugeOfAContextAboveItsSizeIsFull` now expects `.gauge(fraction: 1, percentage: 200)`.
    - Also fixed: a warning in `StatusLineGauge` (a main-actor static property in a Sendable closure). `StatusLineText.iconBaselineOffset` is now `nonisolated`.

    ### implement — changed
    - evidence: Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift, StatusLineView.swift; Tests/AgentViewKitTests/StatusLine/StatusLineGaugeTests.swift, StatusLineGaugeViewTests.swift. `swift test`: 2347 tests in 292 suites passed, and 58 tests in 12 suites passed, 0 warnings. `swift build --build-tests --package-path IntegrationTests`: Build complete.
    - next: review.
  timestamp: 2026-12-01T19:14:55.349962+00:00
- actor: claude-code
  id: 01m8sgsjk1rg84d2sxpp1qfvwx
  text: |-
    ### review — clean
    - evidence: `review sha 388f876e~1..388f876e`, 0 findings (0 confirmed, 0 refuted, 7 attempted, 0 failed). The item of the 12:51 section is checked: the gauge uses the integer percentage of the text. Full `swift test` on main 9cb4476c is green (2350 + 58).
    - next: Move to done.
  timestamp: 2026-12-01T19:20:05.985513+00:00
position_column: done
position_ordinal: ffffffffe380
title: 'A $gauge reference in the context module: a SwiftUI Gauge of the context used'
---
## What
User order (Testudo ^1c29x01, D228): "a context usage meter ... a swiftui guage showing how much context is used".

Add `gauge` to `ContextModule.references` (`Sources/AgentViewKit/StatusLine/StatusLineModules.swift:534`). The renderer (`StatusLineRenderer.swift`) gives a new span kind for it (for example `.gauge(fraction:)` in the span enum), and `StatusLineView` draws it as a SwiftUI `Gauge` with the circular capacity style (`.accessoryCircularCapacity`, or the closest style on macOS), small enough for one line:
- value = used / size of the `usage` update (`input.contextUsed`, `input.contextSize`), clamped to 0...1;
- tint = the style of the first `thresholds` entry whose `below` is above the percentage (the same rule as the text style of the module);
- accessibility value "<n>% of context used" (localized);
- nothing when the session has no usage (no size, or size 0). (Changed by the comment of 2026-12-01: with no usage, the gauge is empty (0%), with the value "0% of context used".)
The plain-text form of the span (for the text rendering and the accessibility label of the line) gives the percentage. The `statusline` presets do not change.

## Acceptance Criteria
- [x] A format with `$gauge` renders a gauge span with the used fraction, and an empty gauge (0%) without usage (the comment of 2026-12-01).
- [x] The gauge tint follows the thresholds.
- [x] The view draws a SwiftUI `Gauge` for the span, with the accessibility value.

## Tests
- [x] Unit tests in `Tests/AgentViewKitTests/StatusLine/`: the fraction (with clamping), the empty gauge without usage, the tint at each threshold, the accessibility text. RED first.
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar

## Review Findings (2026-12-01 12:51)

> Scope: `review sha 8a6e856f~1..8a6e856f` — reviewed the diffs only — lines this change added or modified. 5 file(s) reviewed, 1 not reviewed.

> 1 file(s) not reviewed — no validator matched:
> - `Sources/AgentViewKit/Resources/Localizable.xcstrings` — no validator matches this file

- [x] `Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift:82` `completeness/invariant-propagation` — The gauge percentage is rounded from the fraction, but the text percentage is rounded from the integer counts. The two roundings can differ at a half-way value. For used=29 and size=200, the text percentage is 15 (29*100/200 = 14.5, rounded away from zero), but the gauge fraction 29/200 is stored as about 0.144999999999999990, and times 100 it is about 14.499999999999998, which rounds to 14. The same line then shows "15%" in the text and "14%" in the gauge's accessibility value and plain text. The percentage must come from one rule at every site. Derive the gauge's percentage from `percentage(used:size:)`, or pass the integer percentage to the gauge so that the text, the plain text and the accessibility value all use the same number. Add a test with used=29 and size=200 that asserts the gauge's accessibility value is "15% of context used", the same as the text percentage.
