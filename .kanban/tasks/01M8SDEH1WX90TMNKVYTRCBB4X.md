---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sdqfeqsbb30an2bsweb1c6
  text: |-
    Research:
    - The kit has a type `StatusBar` already (AgentViewKitStyle, the message bar). The bar presets get the name `StatusBars` and the decode gets `StatusBarSetting`, as the card tells.
    - `StatusLineSetting.Resolver` uses the static key `statusline` and the `StatusLines` presets. The change gives the resolver the key and the preset set as values, so `statusbar` uses the same rules with no copy.
    - `StatusLines.named(_:)` and `defaultDefinition` go to a protocol extension (`StatusLinePresets`), so `StatusBars` has no copy of them.
    - The folder follow of `StatusLineView` (the `.task` and the end-of-turn refresh) goes to a new file as one modifier, so the bar uses it with no copy. The follow reads the folder only when the format has a module that needs it (`directory`, git, `languages`), so the default bar starts no second git read in each composer.
    - The bar items use `StatusLinePieceText` (the span views of the line) on `.capsuleGlass()` of EditorKit. The other agent (^weywm7x) changes the span kinds; this card does not change `StatusLineText`.
  timestamp: 2026-12-01T18:26:31.511477+00:00
- actor: claude-code
  id: 01m8seqwyj9nmga1jeaz23nr7c
  text: |-
    ### implement — changed
    - evidence: commit 6079c41a on branch worktree-agent-aa4175071f499fd57. `swift test`: 2315 tests in 289 suites and 58 tests in 12 suites pass, 0 failures. RED first: the new tests did not compile before the feature (no `StatusBars`, `StatusBarSetting`, `statusBarDefinition`, `.statusBar(_:)`, `StatusBarItems`, `readsFolder`). 21 new unit tests (StatusBarSettingTests, StatusBarEnvironmentTests, StatusBarItemsTests). The hosted test `IntegrationTests/.../Input/StatusBarAccessoryHostedTests.swift` (4 tests) compiles (`swift build --build-tests --package-path IntegrationTests`). It did not run: a window run needs a GO.
    - New public API: `StatusLinePresets` (protocol; `defaultDefinition` and `named(_:)` moved to its extension, so `StatusLines` keeps them), `StatusBars`, `StatusBarSetting` (`key`, `resolve(_:)`), `EnvironmentValues.statusBarDefinition`, `View.statusBar(_:)`.
    - Changes in StatusLineView.swift are small: the folder task and the clock moved to the new files `StatusLineFolderFollow.swift` and `StatusLineClock.swift`. `StatusLineText` did not change (^weywm7x adds the gauge span there).
    - Behavior change: the folder follow reads the folder only when the format shows `directory`, a git module or `languages`. The default bar thus starts no second git read in each composer.
    - Discovery: a worktree with no Package.resolved resolves the newest mains, and FoundationModelsACPAgent then does not compile (`missing argument for parameter 'standard'` in AgentConfiguration.swift). A copy of the Package.resolved of the main checkout corrects it.
    - ARCHITECTURE.md (the status line paragraph) needs one sentence about the status bar. This card did not edit it, so that the merge with ^weywm7x stays easy.
    - next: the hosted test run after a GO, then /review.
  timestamp: 2026-12-01T18:44:13.906056+00:00
- actor: claude-code
  id: 01m8sfbcsbf8mgta8ct3k313r4
  text: |-
    ### review — findings
    - evidence: review sha 6079c41a~1..6079c41a; 4 findings (4 confirmed, 8 refuted) — Sources/AgentViewKit/StatusLine/StatusBarItems.swift:73, Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:27, Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:37, Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:79. The full swift test on merged main 50a4a886 is green (2343 + 58). StatusBarAccessoryHostedTests is compiled but not run; the window run needs a GO.
    - next: implement the 4 open items in "Review Findings (2026-12-01 12:50)", then review again. The card stays in review.
  timestamp: 2026-12-01T18:54:52.715538+00:00
- actor: claude-code
  id: 01m8sgfxh4sr9p3n8j3hdfc3sx
  text: |-
    Review findings of 2026-12-01 12:50 are fixed (4 of 4).
    - Duplication: the new `StatusLineRenderer.render(_:input:at:)` sets the date of the input and renders. `StatusBarItems` and `StatusLineContent.line(at:)` both call it. The private copy in `StatusBarItems` is removed. Test `renderAtATimeShowsThatTime` in StatusLineRendererTests (RED: no such function; GREEN after the change).
    - Reuse: `StatusLineSettingUnderTest` (in StatusLineSettingTests.swift) holds the key, the default preset and the resolve function of the `statusline` and the `statusbar` settings. `eachPresetUsesOnlyKnownModulesAndCodesWithNoLoss` runs on `StatusLines.builtin + StatusBars.builtin`. `noSettingIsTheDefaultPreset` and `wrongValueIsAProblemAndKeepsThePresetModule` run on the two settings. The three bar copies are removed from StatusBarSettingTests.swift.
    - Note: the type of the test arguments must be `nonisolated`, because the test target isolates to the main actor by default.

    ### implement — changed
    - evidence: Sources/AgentViewKit/StatusLine/StatusLineRenderer.swift, StatusBarItems.swift, StatusLineView.swift; Tests/AgentViewKitTests/StatusLine/StatusLineRendererTests.swift, StatusLineSettingTests.swift, StatusBarSettingTests.swift. `swift test`: 2347 tests in 292 suites passed, and 58 tests in 12 suites passed, 0 warnings. `swift build --build-tests --package-path IntegrationTests`: Build complete. No hosted test was run.
    - next: review. The hosted test of the accessory row and its criterion stay open (a window run needs a GO).
  timestamp: 2026-12-01T19:14:49.508223+00:00
- actor: claude-code
  id: 01m8sgsgk84kfcg0rvdavw1fsn
  text: |-
    ### review — clean
    - evidence: `review sha 388f876e~1..388f876e`, 0 findings (0 confirmed, 0 refuted, 7 attempted, 0 failed). All four items of the 12:50 section are checked. Full `swift test` on main 9cb4476c is green (2350 + 58). IntegrationTests builds.
    - next: The card stays in review. The hosted test item (IntegrationTests, the accessory row shows the bar items) and the related acceptance item wait for a window run.
  timestamp: 2026-12-01T19:20:03.944033+00:00
- actor: claude-code
  id: 01m8ss3cbqq014jkcyqvhgr4ap
  text: |-
    ### done on the user's order "do not wait for ci" (2026-12-01)
    - Unit tests green on main (2350 + 58); the review is clean; `StatusBarAccessoryHostedTests` compiles. The hosted test did not run locally (the GUI belongs to the user); the CI Integration job of main 5555cf48 runs it. If it fails there, a new card follows.
  timestamp: 2026-12-01T21:45:15.895941+00:00
position_column: done
position_ordinal: ffffffffe680
title: 'A second status line: the status bar of the composer (setting key statusbar, .statusBar(_:), glass items in the accessory row)'
---
## What
User order (Testudo card ^1c29x01, D228, adds to D194): "we have room below the input box, to the left of the send button where we can put a glass items -- in effect that row below is a status bar ... configurable top and botom status widgets?"

1. A new setting key `statusbar` with the same model as `statusline`: `StatusLineDefinition`, presets, format, modules, and the same merge and error rules (`Sources/AgentViewKit/StatusLine/StatusLineSetting.swift`). Its presets are separate from the `statusline` presets (`StatusLines` in `StatusLineDefinition.swift`): add a status-bar preset set (for example `StatusBars` with `default` and `minimal`). Until card ^C sets the gauge presets, the bar defaults may be `$context` with `$percentage%`.
2. Environment: `@Entry statusBarDefinition` and a public `.statusBar(_:)` modifier beside `.statusLine(_:)` (`StatusLineEnvironment.swift`).
3. Display: in `DefaultPromptAccessory` (`Sources/AgentViewKit/Input/DefaultPromptAccessory.swift`), after the `PermissionModePicker` and before the `Spacer`/mic/Stop/Send, show the bar: each module item of the rendered bar is one glass item of the row (the container of the floating controls, `.editorButtonSurface(.content)` as the buttons of the row). Reuse the renderer and the span views of `StatusLineView` (no copy). No buttons on the bar (D193 (f)); no help text. With no item, the bar shows nothing.

## Acceptance Criteria
- [x] A `statusbar` setting decodes and merges with the same rules and errors as `statusline`.
- [x] `.statusBar(_:)` sets the bar of the composer; `.statusLine(_:)` does not change it.
- [ ] The accessory row shows each item of the bar as its own glass item, between the mode picker and the Spacer.

## Tests
- [x] Unit tests: the decode and the merge of `statusbar` (good keys, a preset name, a wrong value keeps the preset with an error) in `Tests/AgentViewKitTests/StatusLine/`.
- [ ] A hosted test (IntegrationTests) that the accessory row shows the bar items. Window runs need a GO from testudoapp-4f.
- [x] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar

## Review Findings (2026-12-01 12:50)

> Scope: `review sha 6079c41a~1..6079c41a` — reviewed the diffs only — lines this change added or modified. 13 file(s) reviewed, 0 not reviewed.

- [x] `Sources/AgentViewKit/StatusLine/StatusBarItems.swift:73` `duplication/duplication` — The new `render(_:at:)` copies the logic of `StatusLineContent.line(at:)` in StatusLineView.swift. Both copy the input, set `date`, and call `StatusLineRenderer.render(definition, input:)`. A later change to the render step, such as a new input field or a different date rule, must be made in both places, or the status line and the status bar drift apart. Extract one shared function, for example a static `StatusLineRenderer` helper or a `StatusLineView` static func `render(_ definition: StatusLineDefinition, input: StatusLineInput, at date: Date) -> StatusLineRendering`. Call it from `StatusBarItems.render`. Changing `StatusLineContent.line(at:)` to call the same helper is a separate piece of work, because the counterpart is outside this change.
- [x] `Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:27` `reuse/reuse` — The new test eachBarPresetUsesOnlyKnownModulesAndCodesWithNoLoss repeats the same check as the status line test of the same shape. The bar and line presets differ only by the presets type, so the check is duplicated instead of shared. Two copies drift apart when the check changes. Make one parameterized test over a preset list that holds both StatusLines.builtin and StatusBars.builtin, or a shared helper that takes the presets type. Remove the bar copy.
- [x] `Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:37` `reuse/reuse` — The new test noSettingIsTheDefaultBarPreset repeats the no-setting check of the status line. Only the setting and the default differ. The logic is copied, not shared. Fold this check into the shared parameterized test over the two setting decoders, with the default definition as a parameter. Remove the copy.
- [x] `Tests/AgentViewKitTests/StatusLine/StatusBarSettingTests.swift:79` `reuse/reuse` — The new test wrongValueIsAProblemAndKeepsTheBarPresetModule repeats the wrong value check of the status line. The same merge and problem code is tested twice with different data. Use one shared parameterized test for the wrong value case over both decoders. Remove this copy.
