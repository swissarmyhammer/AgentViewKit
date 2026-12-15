---
assignees:
- claude-code
depends_on:
- 01M9H1J7FHX6SGV048KGJKM73W
position_column: todo
position_ordinal: a280
title: StatusBar.Action command form and public ReloadPhase start/end (for SnapshotViewKit)
---
## Why
SnapshotViewKit (snapshotviewkit-97, SVK card ^yy83jk0) draws its Reload and Put Back status-bar buttons as `EditorButton(command:)` through its own StatusBarActionStyle table, and it repeats the reload-phase rule. With a command form in AgentViewKitStyle, SVK can drop both copies. This follows the user's rule: every behavior is a named command, and a button runs the command (D137, D255).

## What
- Sources/AgentViewKitStyle/Status/StatusBar.swift:175 `StatusBar.Action`: add a command form, for example `StatusBar.Action(command: CommandID, identifier:)`. The bar draws it as `EditorButton(command:look: .action)`. The title, symbol, availability and the reason come from the registered command, not from the Action.
- Keep the closure form for now, or move kit callers to the command form if each has a command. Tell the user if a caller has no command.
- Sources/AgentViewKitStyle/Status/StreamBannerContent.swift:40/51: make `ReloadPhase.startReload()` and `endReload(_:in:)` public, with DocC.
- No tooltip on the icon-only form (the user's no-tooltips rule; see ^zs51pw4).

## Tests
- [ ] A unit test: the command form draws the command's title and runs the command on press, with no closure.
- [ ] A unit test: the button is off when the command is not available.
- [ ] Unit tests for public `startReload()` / `endReload(_:in:)` (a stale id does not change the phase).
- [ ] A hosted test: a press of the command-form bar button runs the command.

## Done
- Send the main commit id to snapshotviewkit-97 when it lands.

Depends on ^gjkm73w (EditorKit main ≥ c09228ba has the command button forms).