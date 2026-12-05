---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xvdrta476dx1cc5b7fpcx
  text: 'Research: the round item of the row agrees with the gauge item of `StatusBarItems` (`statusBarItemShape(isGauge:)`): `.frame(width: DefaultPromptAccessory.rowItemHeight).composerRowItem().capsuleGlass()`. A capsule on a square is a circle. `SessionModel.preview(transcript:)` with `.error(code:message:)` gives the error entry for the Show Error test. The subtask of the `Form.bar` form says "Not sure, ask the user": not done.'
  timestamp: 2026-12-05T11:01:27.962924+00:00
position_column: doing
position_ordinal: '8180'
title: 'Composer state line: the agent state shows only its symbol'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a state indicator shows only its symbol. The state text is the tooltip (`.help`) and the accessibility label.

## What

File: `Sources/AgentViewKit/Status/StateBanner.swift`, types `StateBanner` and `StateLine` (private).

Current look (gallery images `screens/thread-light.png` and `screens/banners-light.png`, and `composer-field-*` of `GlassSnapshotTests`): the accessory row of the composer shows a glass capsule with the state symbol and the title, for example a check mark and "The response is complete", or an error symbol and "The response failed". The round Show Error button follows it and already shows only its icon.

- [ ] `StateLine.body`: the capsule shows only `EditorSymbolImage(systemName: message.symbolName, tone: message.severity.tone, isLive: message.isOngoing)`. Remove the `Text(message.title)`. The item is round, as the round buttons of the row are (`circleAction(identifier:)` in `Sources/AgentViewKit/Theme/CircleAction.swift` is the look to agree with), on the same capsule glass, at the row height (`composerRowItem()`).
- [ ] The `.help` text and the accessibility label of the item stay `StatusTitleText.label(title: message.title, explanation: message.explanation)`. Keep `message.identifier` (for example `state-banner-end-turn`) on the item, `StateBanner.bannerIdentifier` on the line, and `StateBanner.showErrorIdentifier` on the button.
- [ ] Update the doc comments of `StateLine` and of `StateBanner.Form.line` that tell of the title text.
- [ ] Not sure, ask the user before you do this subtask: the `StateBanner.Form.bar` form (`StateBanner.bar(_:showError:)`, shown by `AgentThreadView.floatingControls` when the composer does not show the state) shows the state symbol, the title and the explanation in a `StatusBar`. It is the same state indicator, so the rule can apply to it. The reason of the doubt: `StatusBar` (`Sources/AgentViewKitStyle/Status/StatusBar.swift`) is also the bar of the notices and of the stream banners, whose text is a message and not a state, and a bar with only a symbol is not a bar. A possible change is that a thread with no composer state line shows the same round symbol item in place of the bar.

Do not change `StateBanner.message(for:hasPendingRequests:)`: the texts stay, as the tooltip and the label.

## Acceptance Criteria

- [ ] The state item of the composer row shows no title text. Its width is equal to its height (the row height).
- [ ] The item has the title, and the explanation when there is one, as its accessibility label and as its help text.
- [ ] The symbol keeps the tone of the severity and the live effect while the agent runs.
- [ ] A state with an error entry still shows the round Show Error button after the item.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Status/StateLineIconOnlyTests.swift`: for a running state, an end-turn state and a failed state (decode them as `StateBannerStopReasonTests.decodeState` does), lay out `StateBanner(session:form: .line)` with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). Read the frame of the element with the identifier of the message: its width is equal to its height. This fails before the change, because the capsule hugs the title.
- [ ] The same file: the accessibility label of that element is `StatusTitleText.label(title:explanation:)` of the message.
- [ ] The same file: with a transcript that has an error entry and an `onShowError` closure, the element `StateBanner.showErrorIdentifier` is in the layout.
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images that show the line: `composer-field-idle`, `composer-field-running`, `composer-field-failed`, `composer-field-recording` (`ScreenshotTests/Tests/ScreenshotTests/GlassSnapshotTests.swift`), `bottom-bar-buttons` and `thread` (`HostedSnapshotTests.swift`), and the review screens. Look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first.
- [ ] Run `swift test --filter StateLine` and `swift test --filter StateBanner`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.