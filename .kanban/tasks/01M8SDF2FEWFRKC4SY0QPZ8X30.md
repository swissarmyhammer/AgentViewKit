---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sdfdh6badv3hft1ye7868f
  text: 'Correction: the What names the cards wrongly. The status bar card is ^trcbb4x (01M8SDEH1WX90TMNKVYTRCBB4X), and the `$gauge` card is ^weywm7x (01M8SDEPXEZXXNWS4YWWEYWM7X). The depends_on links are correct.'
  timestamp: 2026-12-01T18:22:07.398605+00:00
- actor: claude-code
  id: 01m8sf78wg8rx8cwzcstzecrxs
  text: |-
    Research (implement):
    - `StatusBars.builtin` (StatusBars.swift) has `default` and `minimal`, both `$context` with the context format `$percentage%`. `statusBarDefinition` and `StatusBarSetting.resolve(nil)` already give `StatusBars.defaultDefinition` (tests exist: StatusBarEnvironmentTests, StatusBarSettingTests).
    - The bar draws each item with `StatusLinePieceText` -> `StatusLineText`. `StatusLineText.body` already draws a part with a gauge run as `gaugeRow` (`StatusLineGaugeSegment` + `StatusLineGauge`). Thus the bar reuses the gauge view with no change of the drawing path.
    - `StatusBarItems.items(of:)` keeps each piece with a module. The renderer gives the `context` module an empty gauge with no usage, so an item with only the empty gauge is kept.
    - Discovery: with the card format `$gauge $percentage%` and no usage, the module renders [gauge, " ", "%"] (only `$gauge` has a value before the first `usage` update, by ^weywm7x). Thus the item shows the empty gauge and a bare "%". A group `$gauge( $percentage%)` would remove it, but the card names the format `$gauge $percentage%`. I keep the card format and record a follow-up task.
  timestamp: 2026-12-01T18:52:37.648095+00:00
- actor: claude-code
  id: 01m8sfqnxptqs905k1sw1bexaa
  text: |-
    ### implement — changed
    - evidence: `swift test` green: 2348 tests in 292 suites, and 58 tests in 12 suites, 0 failures. RED seen first for 6 new or changed unit tests (the preset formats, the default with no key, the empty gauge item, the bar view). `swift build --build-tests --package-path IntegrationTests`: success with no errors and no warnings. I did not run the hosted test (a window run needs a GO).
    - files: Sources/AgentViewKit/StatusLine/StatusBars.swift (presets `$gauge $percentage%` and `$gauge`), Sources/AgentViewKit/StatusLine/StatusBarItems.swift and Sources/AgentViewKit/Input/DefaultPromptAccessory.swift (doc comments), ARCHITECTURE.md (status bar and `$gauge` in the status line paragraph), Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift, StatusBarItemsTests.swift, new StatusBarGaugeViewTests.swift, IntegrationTests/Tests/IntegrationTests/Input/StatusBarAccessoryHostedTests.swift, IntegrationTests/Tests/IntegrationTests/Commands/AgentCommandDeclinedKeyHostedTests.swift.
    - notes: (1) The bar already draws the gauge through `StatusLinePieceText` -> `StatusLineText.gaugeRow`, so no drawing code changed. (2) A bar item is a container element with no button trait, so SwiftUI puts the gauge value ("0% of context used") in `accessibilityValueDescription`, not in `accessibilityValue`. The tests read that field. (3) The hosted target did not compile on main: `AgentCommandDeclinedKeyHostedTests` gave `submit: {}` after commit 07ad9df8 made the hook return `Task<Void, Never>?`. I changed it to `submit: { nil }`, as the unit tests do. IntegrationTests/Package.resolved (git-ignored) now has the root pins. (4) Follow-up ^2k787hf: with no usage, the default item shows a bare "%" after the empty gauge.
    - next: the hosted test item stays open until a window run gets a GO; then /review.
  timestamp: 2026-12-01T19:01:35.286337+00:00
- actor: claude-code
  id: 01m8sgvnqe0gw7rcs8xg77d9j2
  text: |-
    ### review — clean
    - evidence: review sha 2dc6fc9d~1..2dc6fc9d. 7 files reviewed. 0 findings, 0 confirmed, 0 refuted. The `.kanban/` files are ignored. No validator matches `ARCHITECTURE.md`. Full `swift test` on main 9cb4476c is green (2350 + 58).
    - checklist: All items that the evidence supports are checked. The hosted test item stays open. The hosted test compiles, but it did not run (it waits for a window GO from testudoapp-4f).
    - next: The card stays in review. Do a window run of the hosted test, then move the card to done.
  timestamp: 2026-12-01T19:21:14.734770+00:00
- actor: claude-code
  id: 01m8ss3ese7t1fhzp3jf6egc2q
  text: |-
    ### done on the user's order "do not wait for ci" (2026-12-01)
    - Unit tests green on main (2350 + 58); the review is clean; the hosted test compiles and runs in the CI Integration job of main 5555cf48. If it fails there, a new card follows.
  timestamp: 2026-12-01T21:45:18.382172+00:00
depends_on:
- 01M8SDEH1WX90TMNKVYTRCBB4X
- 01M8SDEPXEZXXNWS4YWWEYWM7X
position_column: done
position_ordinal: ffffffffe780
title: Status bar presets with the context gauge, on by default
---
## What
User order (Testudo ^1c29x01, D228), and the addition: "the content use should be 'on by default'".

After ^tryrcbb4x (the status bar) and ^wweywm7x (the `$gauge` reference):
1. The status-bar presets: `default` = the `$context` module with the context format `$gauge $percentage%`; `minimal` = `$context` with `$gauge` only. The `statusline` presets do not change.
2. On by default: with no `statusbar` key in any config, the `default` bar preset applies, so the gauge shows in the composer row of each session. The default value of the bar environment is this preset; the host needs no opt-in.
3. Before the first `usage` update, the gauge shows empty (0%), not nothing, so it is always visible (^wweywm7x gives the empty gauge).

## Acceptance Criteria
- [x] The `default` and `minimal` bar presets have the formats above; the `statusline` presets are the same as before.
- [x] With no `statusbar` setting, the composer row shows the context gauge.
- [x] Before a `usage` update, the gauge shows at 0%.

## Tests
- [x] Unit tests for the presets and for the default (no key) in `Tests/AgentViewKitTests/StatusLine/`. RED first.
- [ ] A hosted test that a session with no usage shows the gauge in the accessory row (window run needs a GO from testudoapp-4f).
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar