---
assignees:
- claude-code
position_column: todo
position_ordinal: '8380'
title: 'Status bars: the action button of each bar shows only its icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. The title is the tooltip (`.help`) and the accessibility label.

## What

Current look: the button of a `StatusBar` shows its icon and its caption when the bar has room (`StatusBar.Action.isIconOnly` is `false` by default). Only the Dismiss button (`StatusBar.Action.makeDismiss(identifier:perform:)`) shows its icon alone (gallery image `screens/banners-light.png`). The bars with a caption are: "Show Error" of the state bar, "Reload" of the stream banner, and "Show" of the bar "Another session needs you".

- [ ] `Sources/AgentViewKitStyle/Status/StatusBarActionStyle.swift`, `StatusBarActionButton.body`: the `EditorButton` always has `.editorButtonCaptions(.hidden)`. EditorKit then gives the title as the tooltip and the accessibility label.
- [ ] `Sources/AgentViewKitStyle/Status/StatusBar.swift`, `StatusBar.Action`: remove the `isIconOnly` property and its `init` parameter, because each action is now icon only. Update `makeDismiss(identifier:perform:)` and the doc comments ("the SF Symbol name that the button shows before its text").
- [ ] Check each call site, and keep each identifier: `StateBanner.bar(_:showError:)` in `Sources/AgentViewKit/Status/StateBanner.swift` (`StateBanner.showErrorIdentifier`), `StatusBar.Action.reload(identifier:isEnabled:phase:perform:)` in `Sources/AgentViewKitStyle/Status/StreamBannerContent.swift` (the identifier that the caller gives, for example `SessionStreamBanner.reloadIdentifier`; keep the hint "Reads the latest state again."), and `Sources/AgentViewKit/Status/SessionTreeBanners.swift` (`jumpIdentifier`, `session-waiting-descendant-jump`).
- [ ] The Reload button is disabled while a reload runs (`isEnabled`). Make sure that the icon-only button still shows the disabled state.
- [ ] `AgentViewKitStyle` is shared with other view kits. Search the workspace for other users of `isIconOnly` (today only `Tests/AgentViewKitStyleTests/StatusBarDismissTests.swift` reads it) and correct them.

## Acceptance Criteria

- [ ] In a wide bar, the Show Error, the Reload and the Show button each show only their icon, as a circle in the action look, the same as the Dismiss button.
- [ ] Each button has its title as its accessibility label, and keeps its identifier and its hint.
- [ ] A disabled action (`isEnabled: false`) still shows a disabled icon-only button.

## Tests

- [ ] `Tests/AgentViewKitStyleTests/StatusBarDismissTests.swift`: the two tests that read `isIconOnly` change to behavior tests. Lay out a wide `StatusBar` with an action that has a title and a symbol, in an `NSHostingView` in a window that is never ordered in (the way of `ControlProbe` in `Tests/AgentViewKitTests/Helpers/ControlProbe.swift`; use what `Tests/AgentViewKitStyleTests/StatusBarPlacementTests.swift` uses for a layout). The frame of the button has the same width as the frame of the button of `StatusBar.Action.makeDismiss`. This fails before the change, because the wide bar shows the caption.
- [ ] The same file: the accessibility label of the button is the title of the action.
- [ ] `Tests/AgentViewKitStyleTests/StreamBannerContentTests.swift`: keep the tests green; add a check that the reload action has its title and its hint.
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Update the gallery images that show a bar button: `status-banner`, `status-bar-title-lines`, `session-notice`, `statuses` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`) and the `banners` review screen. Look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first.
- [ ] Run `swift test --filter StatusBar` and `swift test --filter StreamBanner`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.