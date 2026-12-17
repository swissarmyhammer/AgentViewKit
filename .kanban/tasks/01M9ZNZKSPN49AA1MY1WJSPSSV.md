---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd480
title: 'Paths: the directory of the status line and the status bar is path-bar text, not a path chip (decide)'
---
## Where

- The forms of the path: `Sources/AgentViewKit/StatusLine/StatusLineDirectory.swift:13-27,133-140` and `StatusLine/StatusLineRenderer.swift:387-397`.
- The view of the module: `StatusLine/StatusLineView.swift:253-266` (a `PressButton` around `StatusLinePieceText`), the forms it picks from at `:349-363`.
- The tooltip: `StatusLineRenderer.swift:300` (`help: id == .directory ? input.cwd : nil`), shown by `statusLineHelp` (`StatusLineView.swift:302-309`); the line gives it as its accessibility value (`:191`).
- Gallery images: `status-line`, `thread-header`, `status-bar-context`, `status-bar-title-lines`, `bottom-bar-buttons`.

## What shows today

The working folder as Finder shows a path in its path bar: display names with ` › ` between them, `~` for the home folder, `iCloud Drive` for a container, the folder of the repository root in its own style. Narrower forms take whole names out of the middle and show one `…`; the narrowest form keeps the last folder (`keptLastFolders = 1`; the user, 2026-11-23: "Keep last folder"). The whole path is the tooltip. It has no folder icon, and it is text of the line, not a chip. This is decision D194 (f).

## The inconsistency

It is the one place where a path is styled text with separators of its own, and the one place with an ellipsis in a path. The path chip shows `name  ~/parent`; the line shows `~ › code › … › AgentViewKit`. The same folder of the same session reads two ways in one window (status line and session inspector).

## Design question

Should the directory module become the path chip? Recommendation: no, keep the path-bar text in the line. The line is one formatted text that the user configures (format, style of each span, `truncate_to_repo`, substitutions), and its narrower forms already follow "never cut a name". Change only what makes it agree with the chip:

1. Below the narrowest form (the last folder does not fit), the module shows the folder icon alone, as the chip does, not a cut name. Check first what the line does today at that width (`.lineLimit(1)` at `StatusLineView.swift:181`).
2. The tooltip shows the path as the chip writes it: with `~` for the home folder. The accessibility value stays the whole absolute path.
3. The module gets the context menu of its folder (Open, Reveal in Finder, Copy Path), as a path chip of the kit has.

If the answer is "yes, a chip": the module draws the kit's folder chip in place of its spans, and D194 (f) and the `directory` options that style spans go away. That is a break of the status line format; record the decision before the work.

## Test that proves it

`Tests/AgentViewKitTests/StatusLine/` (the directory form tests) and the hosted status line tests: at a width less than the narrowest form, the `status-line-directory` element is still there, shows the folder icon and no cut text, and has the accessibility value of the whole path; the tooltip text starts with `~` for a folder under the home folder. Record `status-line` again with one very narrow column.

#paths #statusbar #design