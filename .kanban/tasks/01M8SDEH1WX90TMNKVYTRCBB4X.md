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
position_column: doing
position_ordinal: '80'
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