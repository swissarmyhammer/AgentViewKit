---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8980
title: 'Status line: a visible sign when the folder is not watched (choice of the user)'
---
`StatusLineModel.watchState` (commit 81676570) tells whether FSEvents gives the changes of the folder: `off`, `notWatched(markerError:)`, `live`, `failed`. The view shows nothing of it now. The coordinator (2026-12-07): the model state is enough for now; a visible sign is a product choice of the user. Build none until the user chooses.

Forms to show the user:
1. Help text only. The git and directory modules get a help text, for example "Changes in this folder can show late: macOS has not confirmed the watch yet" (notWatched) or "This folder is read only at the end of each turn" (failed). The line looks the same.
2. Dimmed git modules. While the state is `notWatched` for longer than the first proof or is `failed`, the branch and status show in the `tertiary` style, with the help text of form 1. A `live` state shows the normal style.
3. A symbol for `failed` only. One small SF Symbol after the git status (for example `exclamationmark.arrow.triangle.2.circlepath`), with the help text and an accessibility value. `notWatched` shows nothing, because it is normal for some seconds after each start.

Open point for each form: `notWatched(markerError:)` with an error (a folder of a different owner, a read-only volume) can stay for the whole session, so it is closer to `failed` than to the normal start. #feature

## Decision (2026-12-08)

The user chose: "Yes, a small warning icon". The tooltip tells that the folder is not watched AND why: the reason comes from the state (the marker error, such as a different owner or a read-only volume, or the cause of `failed`), not one fixed text.

Implementation: `StatusLineWatchSign.sign(for:)` (`Sources/AgentViewKit/StatusLine/StatusLineWatchSign.swift`) is the one function that decides the sign. `failed` now carries its `FolderWatchError`. A sign shows for `failed` and for `notWatched` with a marker error. No sign shows for `notWatched(nil)`, `off` and `live`. The symbol `exclamationmark.arrow.triangle.2.circlepath` (`AgentSymbol.folderNotWatched`) shows after the folder and git modules, in the secondary color, with the help as its tooltip and accessibility value.
