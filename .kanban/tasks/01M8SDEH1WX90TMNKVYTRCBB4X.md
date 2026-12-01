---
assignees:
- claude-code
position_column: todo
position_ordinal: '80'
title: 'A second status line: the status bar of the composer (setting key statusbar, .statusBar(_:), glass items in the accessory row)'
---
## What
User order (Testudo card ^1c29x01, D228, adds to D194): "we have room below the input box, to the left of the send button where we can put a glass items -- in effect that row below is a status bar ... configurable top and botom status widgets?"

1. A new setting key `statusbar` with the same model as `statusline`: `StatusLineDefinition`, presets, format, modules, and the same merge and error rules (`Sources/AgentViewKit/StatusLine/StatusLineSetting.swift`). Its presets are separate from the `statusline` presets (`StatusLines` in `StatusLineDefinition.swift`): add a status-bar preset set (for example `StatusBars` with `default` and `minimal`). Until card ^C sets the gauge presets, the bar defaults may be `$context` with `$percentage%`.
2. Environment: `@Entry statusBarDefinition` and a public `.statusBar(_:)` modifier beside `.statusLine(_:)` (`StatusLineEnvironment.swift`).
3. Display: in `DefaultPromptAccessory` (`Sources/AgentViewKit/Input/DefaultPromptAccessory.swift`), after the `PermissionModePicker` and before the `Spacer`/mic/Stop/Send, show the bar: each module item of the rendered bar is one glass item of the row (the container of the floating controls, `.editorButtonSurface(.content)` as the buttons of the row). Reuse the renderer and the span views of `StatusLineView` (no copy). No buttons on the bar (D193 (f)); no help text. With no item, the bar shows nothing.

## Acceptance Criteria
- [ ] A `statusbar` setting decodes and merges with the same rules and errors as `statusline`.
- [ ] `.statusBar(_:)` sets the bar of the composer; `.statusLine(_:)` does not change it.
- [ ] The accessory row shows each item of the bar as its own glass item, between the mode picker and the Spacer.

## Tests
- [ ] Unit tests: the decode and the merge of `statusbar` (good keys, a preset name, a wrong value keeps the preset with an error) in `Tests/AgentViewKitTests/StatusLine/`.
- [ ] A hosted test (IntegrationTests) that the accessory row shows the bar items. Window runs need a GO from testudoapp-4f.
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar